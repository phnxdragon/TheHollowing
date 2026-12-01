## M1-11 field map (dev JSON, data/maps/field_maps.csv). Two layers of 16x16 metatiles named by the
## Pixel Art Lead's metatiles.json: ground (opaque) and objects (index 0 transparent), Pass 11 §3.
## Pure data + collision; no nodes.
class_name FieldMap
extends RefCounted

var id := ""
var size := Vector2i.ZERO
var ground: Array = []        # [y][x] metatile name ("" = none)
var objects: Array = []
var solid_ground := {}
var solid_objects := {}
var start_cell := Vector2i.ZERO
var start_facing := &"down"
var npcs: Array = []          # {id, cell: Vector2i, facing, beat, sprite, palette, shop}
var triggers: Array = []      # {id, cell, cells, kind, formation, beats, set_flag, need_flag}
var exits: Array = []         # {id, cell, cells, to, need_flag}
var auto_scene := {}          # {beat, flag, need_flag} or empty
var blocked_cells: Array = []  # {cell: Vector2i, need_flag} dusk-solid cells (bible 9c8512f8)
var ground_sheet := ""
var objects_sheet := ""
var location := ""
var tile_palette := ""       # kesh id, e.g. tamar_town
var dusk_tile_palette := ""  # tamar_town_dusk; swapped at dusk load, same tiles/indices
var mist: Array = []         # [y][x] mist metatile name ("" = none). Fill/track = core.
var mist_sheet := ""
var mist_palette := ""       # e.g. mist_gray_ramp_dim
var mist_fog := ""

static func load_map(map_id: String) -> FieldMap:
	var row := DataTables.row("res://data/maps/field_maps.csv", map_id)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(row.file)))
	var m := FieldMap.new()
	m.id = map_id
	m.location = String(row.location)
	m.size = Vector2i(int(d.size[0]), int(d.size[1]))
	m.ground_sheet = String(d.ground_sheet)
	m.objects_sheet = String(d.objects_sheet)
	m.tile_palette = String(d.get("tile_palette", ""))
	m.dusk_tile_palette = String(d.get("dusk_tile_palette", ""))
	m.mist_sheet = String(d.get("mist_sheet", ""))
	m.mist_palette = String(d.get("mist_palette", ""))
	m.mist_fog = String(d.get("mist_fog", ""))
	m.ground = _grid(d.ground, d.ground_legend, m.size)
	m.objects = _grid(d.objects, d.objects_legend, m.size)
	if d.has("mist"):
		m.mist = _grid(d.mist, d.get("mist_legend", {}), m.size)
	for n in d.solid_ground:
		m.solid_ground[String(n)] = true
	for n in d.solid_objects:
		m.solid_objects[String(n)] = true
	m.start_cell = Vector2i(int(d.start.cell[0]), int(d.start.cell[1]))
	m.start_facing = StringName(d.start.facing)
	for n in d.npcs:
		var keys: Array = []
		for k in n.get("keys", []):
			keys.append(String(k))
		m.npcs.append({"id": String(n.id), "cell": Vector2i(int(n.cell[0]), int(n.cell[1])),
			"facing": StringName(n.facing), "dusk_facing": String(n.get("dusk_facing", "")),
			"after_flag": String(n.get("after_flag", "")), "after_facing": String(n.get("after_facing", "")),
			"beat": String(n.beat), "sprite": String(n.sprite),
			"palette": String(n.get("palette", n.sprite)), "keys": keys,
			"need_flag": String(n.get("need_flag", "")),
			"gone_flag": String(n.get("gone_flag", "")),
			"appear_flag": String(n.get("appear_flag", "")),
			"silent_flag": String(n.get("silent_flag", "")),
			"shop": String(n.get("shop", ""))})
	if d.has("auto_scene"):
		m.auto_scene = {"beat": String(d.auto_scene.get("beat", "")), "flag": String(d.auto_scene.get("flag", "")),
			"need_flag": String(d.auto_scene.get("need_flag", ""))}
	for b in d.get("blocked_cells", []):
		m.blocked_cells.append({
			"cell": Vector2i(int(b.cell[0]), int(b.cell[1])),
			"need_flag": String(b.get("need_flag", "")),
		})
	for t in d.triggers:
		var cells: Array = _cells_of(t)
		var beats: Array = []
		for b in t.get("beats", []):
			beats.append(String(b))
		var repeat_beats: Array = []
		for b in t.get("repeat_beats", []):
			repeat_beats.append(String(b))
		m.triggers.append({"id": String(t.id), "cell": cells[0] if cells else Vector2i.ZERO, "cells": cells,
			"kind": String(t.kind), "formation": String(t.get("formation", "")),
			"beats": beats, "repeat_beats": repeat_beats, "seen_flag": String(t.get("seen_flag", "")),
			"set_flag": String(t.get("set_flag", "")), "need_flag": String(t.get("need_flag", ""))})
	for e in d.get("exits", []):
		var cells: Array = _cells_of(e)
		var arrival := Vector2i(-1, -1)
		if e.has("arrival"):
			arrival = Vector2i(int(e.arrival[0]), int(e.arrival[1]))
		m.exits.append({"id": String(e.get("id", "")), "cell": cells[0] if cells else Vector2i.ZERO,
			"cells": cells, "to": String(e.get("to", "")), "need_flag": String(e.get("need_flag", "")),
			"arrival": arrival, "facing": String(e.get("facing", ""))})
	return m

static func _cells_of(d: Dictionary) -> Array:
	var cells: Array = []
	if d.has("cells"):
		for c in d.cells:
			cells.append(Vector2i(int(c[0]), int(c[1])))
	elif d.has("column"):
		var x := int(d.column)
		for y in range(int(d.get("y0", 0)), int(d.get("y1", -1)) + 1):
			cells.append(Vector2i(x, y))
	elif d.has("cell"):
		cells.append(Vector2i(int(d.cell[0]), int(d.cell[1])))
	return cells

const MAP_RULES := "res://data/maps/map_rules.csv"

## Unique sprite palettes on a map (Pass 11 cap, SL L4364: counts Edric). An NPC's palette is
## its "palette" key (a swap such as townsman_old_man), else its sprite id.
static func sprite_palettes(npc_list: Array) -> PackedStringArray:
	var out := PackedStringArray([String(DataTables.row(MAP_RULES, "PLAYER_FIELD_PALETTE").value)])
	for n in npc_list:
		var p := String(n.get("palette", n.get("sprite", "")))
		if p != "" and not (p in out):
			out.append(p)
	return out

## "" if the map is within the cap, else an error line.
static func palette_cap_error(map_id: String, npc_list: Array) -> String:
	var pals := sprite_palettes(npc_list)
	var cap := DataTables.int_of(MAP_RULES, "SPRITE_PALETTES_PER_SCENE")
	return "" if pals.size() <= cap else "%s: %d sprite palettes > %d (%s)" % [map_id, pals.size(), cap, ", ".join(pals)]

static func _grid(rows: Array, legend: Dictionary, sz: Vector2i) -> Array:
	assert(rows.size() == sz.y)
	var out := []
	for y in sz.y:
		var line := String(rows[y])
		assert(line.length() == sz.x)
		var r := []
		for x in sz.x:
			r.append(String(legend.get(line[x], "")))
		out.append(r)
	return out

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y

func npc_at(c: Vector2i, flags: Dictionary = {}) -> Dictionary:
	for n in npcs:
		if n.cell == c and npc_present(n, flags):
			return n
	return {}

## After a shop's lost_at flag (Tamar stall: ch1_dusk) the keeper is gone: an empty
## tile with no text (Pass 7 §7, locked).
func npc_present(n: Dictionary, flags: Dictionary = {}) -> bool:
	var appear := String(n.get("appear_flag", ""))
	if appear != "" and int(flags.get(appear, 0)) == 0:
		return false
	var gone := String(n.get("gone_flag", ""))
	if gone != "" and int(flags.get(gone, 0)) != 0:
		return false
	var shop := String(n.get("shop", ""))
	if shop == "":
		return true
	return not ShopModel.stock(shop, flags).is_empty()

## Facing for the current flags. At dusk, WELL_GIRL uses dusk_facing (right).
func npc_facing(n: Dictionary, flags: Dictionary = {}) -> String:
	var after_flag := String(n.get("after_flag", ""))
	if after_flag != "" and int(flags.get(after_flag, 0)) != 0:
		var af := String(n.get("after_facing", ""))
		if af != "":
			return af
	if int(flags.get("ch1_dusk", 0)) != 0:
		var dusk := String(n.get("dusk_facing", ""))
		if dusk != "":
			return dusk
	return String(n.get("facing", "down"))

## NPCs present under flags (for palette caps per scene, bible 9c8512f8).
func present_npcs(flags: Dictionary = {}) -> Array:
	var out: Array = []
	for n in npcs:
		if npc_present(n, flags):
			out.append(n)
	return out

func sprite_palettes_for(flags: Dictionary = {}) -> PackedStringArray:
	return sprite_palettes(present_npcs(flags))

func palette_cap_error_for(flags: Dictionary = {}) -> String:
	return palette_cap_error(id, present_npcs(flags))

## Roster states the palette cap is checked against: day (no flags), after every
## gone_flag (people have left), and after gone_flags plus appear_flags (people
## have arrived). Appear-only is not a play state on Tamar (Orrin comes after dusk).
func palette_flag_sets() -> Array:
	var gone := PackedStringArray()
	var appear := PackedStringArray()
	for n in npcs:
		var g := String(n.get("gone_flag", ""))
		var a := String(n.get("appear_flag", ""))
		if g != "" and not (g in gone):
			gone.append(g)
		if a != "" and not (a in appear):
			appear.append(a)
	var sets: Array = [{}]
	if gone.size() > 0:
		var mid := {}
		for f in gone:
			mid[f] = 1
		sets.append(mid)
	if appear.size() > 0:
		var late := {}
		for f in gone:
			late[f] = 1
		for f in appear:
			late[f] = 1
		sets.append(late)
	return sets

## Tile palette for the current flags. Dusk loads tamar_town_dusk; day keeps tamar_town.
func tile_palette_for(flags: Dictionary = {}) -> String:
	if int(flags.get("ch1_dusk", 0)) != 0 and dusk_tile_palette != "":
		return dusk_tile_palette
	return tile_palette

## Stall objects are gone at dusk (empty tile, locked Pass 7 §7).
func objects_for(flags: Dictionary = {}) -> Array:
	if int(flags.get("ch1_dusk", 0)) == 0:
		return objects
	var out: Array = []
	for y in objects.size():
		var row: Array = []
		for x in objects[y].size():
			var name := String(objects[y][x])
			row.append("" if name.begins_with("stall_") else name)
		out.append(row)
	return out

func _has_cell(cells: Array, c: Vector2i) -> bool:
	for x in cells:
		if x == c:
			return true
	return false

func mist_at(c: Vector2i) -> String:
	if mist.is_empty() or not in_bounds(c):
		return ""
	return String(mist[c.y][c.x])

## Full Mist cells (fill / track). Edge cells are visual only (bible 8dd1a6aa / 13:45).
func is_mist_core(c: Vector2i) -> bool:
	var n := mist_at(c)
	return n.begins_with("mist_fill") or n.begins_with("mist_track")

## Front face of the 2x2 shrine (shrine_bl / shrine_br). CONFIRM from an adjacent
## cell facing this tile opens the later save prompt (SL 13:45).
func is_shrine_face(c: Vector2i) -> bool:
	var n := object_at(c)
	return n == "shrine_bl" or n == "shrine_br"

func trigger_at(c: Vector2i, flags: Dictionary = {}) -> Dictionary:
	for t in triggers:
		if not _has_cell(t.get("cells", [t.cell]), c):
			continue
		var need := String(t.get("need_flag", ""))
		if need != "" and int(flags.get(need, 0)) == 0:
			continue
		var spent := String(t.get("set_flag", ""))
		if spent != "" and int(flags.get(spent, 0)) != 0:
			continue
		return t
	return {}

func object_at(c: Vector2i) -> String:
	return String(objects[c.y][c.x]) if in_bounds(c) else ""

func is_well(c: Vector2i) -> bool:
	return object_at(c).begins_with("well_")

func exit_at(c: Vector2i, flags: Dictionary = {}) -> Dictionary:
	for e in exits:
		if not _has_cell(e.cells, c):
			continue
		var need := String(e.get("need_flag", ""))
		if need != "" and int(flags.get(need, 0)) == 0:
			continue
		return e
	return {}

## Blocked: off-map, solid ground or object metatile, or an NPC.
func blocked(c: Vector2i, flags: Dictionary = {}) -> bool:
	if not in_bounds(c):
		return true
	for b in blocked_cells:
		if b.cell != c:
			continue
		var need := String(b.get("need_flag", ""))
		if need == "" or int(flags.get(need, 0)) != 0:
			return true
	var obj := String(objects_for(flags)[c.y][c.x]) if in_bounds(c) else ""
	if solid_ground.has(ground[c.y][c.x]) or solid_objects.has(obj):
		return true
	return not npc_at(c, flags).is_empty()
