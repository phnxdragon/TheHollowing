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
var npcs: Array = []          # {id, cell: Vector2i, facing, beat, sprite, palette}
var triggers: Array = []      # {id, cell: Vector2i, kind, formation}
var ground_sheet := ""
var objects_sheet := ""
var location := ""

static func load_map(map_id: String) -> FieldMap:
	var row := DataTables.row("res://data/maps/field_maps.csv", map_id)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(row.file)))
	var m := FieldMap.new()
	m.id = map_id
	m.location = String(row.location)
	m.size = Vector2i(int(d.size[0]), int(d.size[1]))
	m.ground_sheet = String(d.ground_sheet)
	m.objects_sheet = String(d.objects_sheet)
	m.ground = _grid(d.ground, d.ground_legend, m.size)
	m.objects = _grid(d.objects, d.objects_legend, m.size)
	for n in d.solid_ground:
		m.solid_ground[String(n)] = true
	for n in d.solid_objects:
		m.solid_objects[String(n)] = true
	m.start_cell = Vector2i(int(d.start.cell[0]), int(d.start.cell[1]))
	m.start_facing = StringName(d.start.facing)
	for n in d.npcs:
		m.npcs.append({"id": String(n.id), "cell": Vector2i(int(n.cell[0]), int(n.cell[1])),
			"facing": StringName(n.facing), "beat": String(n.beat), "sprite": String(n.sprite),
			"palette": String(n.get("palette", n.sprite))})
	for t in d.triggers:
		m.triggers.append({"id": String(t.id), "cell": Vector2i(int(t.cell[0]), int(t.cell[1])),
			"kind": String(t.kind), "formation": String(t.get("formation", ""))})
	return m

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

func npc_at(c: Vector2i) -> Dictionary:
	for n in npcs:
		if n.cell == c:
			return n
	return {}

func trigger_at(c: Vector2i) -> Dictionary:
	for t in triggers:
		if t.cell == c:
			return t
	return {}

## Blocked: off-map, solid ground or object metatile, or an NPC.
func blocked(c: Vector2i) -> bool:
	if not in_bounds(c):
		return true
	if solid_ground.has(ground[c.y][c.x]) or solid_objects.has(objects[c.y][c.x]):
		return true
	return not npc_at(c).is_empty()
