## M1-11 field view: two TileMapLayers (ground opaque; objects with index 0 transparent, Pass 11 §3),
## Edric (art rev 3b, 16x24) and NPCs. Mist = texture swap on the same tile IDs.
## Townsman (CLEARED, 3 palette swaps) uses its sheet; gray-box only where an asset is missing
## (townswoman, child, girl, Tally guard until cleared). Reads a FieldModel; never reads input.
## Animation ticks on the fixed 60 Hz step (_physics_process), not the render clock (QC-005).
class_name FieldView
extends Node2D

const GRAY := Color(0.45, 0.45, 0.48)
const EDRIC_SHEET := "res://assets/art/sprites/field/edric.png"
const EDRIC_ANIM := "res://assets/art/sprites/field/edric.anim.json"
const NPC_DIR := "res://assets/art/sprites/field/"
const PAL_DIR := "res://assets/art/palettes/sprites/"
const KESH_DIR := "res://assets/art/palettes/kesh/"
# Hash-locked palettes FieldView reads (INDEX / bible 8dd1a6aa). A miss
# or mismatch is a hard error: never fall back (QC-053). In a release build a
# miss shows SYS_DATA_ERROR_01 instead of the map (L4495).
const LOCKED_HEX := {
	"res://assets/art/palettes/kesh/tamar_town.hex":
		"ea08ae18ef233aa836a3edd86b3da1cf09938c46e918447e48d341145a64b37e",
	"res://assets/art/palettes/kesh/tamar_town_dusk.hex":
		"7b21484d9166c443ce40ae558db019c6c01a9d29a271ab4ea530fd04fe66d6af",
	"res://assets/art/palettes/kesh/night_road.hex":
		"f043d58d9c2a5fb3334b35c49f095167883078e1bca2e6e740a9459a5fcf196a",
	"res://assets/art/palettes/shared/mist_gray_ramp.hex":
		"296bf7b8e305b25148b4a986148bb46bad5e707bd89fc3476e96ce66355ccc87",
	"res://assets/art/palettes/shared/mist_gray_ramp_dim.hex":
		"013d4e7fe2c6665a1bce9057f40c45504cb7868b6d69f64b495fb5fdaec43196",
}

var model: FieldModel
var ground: TileMapLayer
var objects: TileMapLayer
var edric: Sprite2D
var npc_nodes := {}
var _npc_anim := {}       # id -> {anim: Dictionary, ticks: int}
var _sources := {}       # layer name -> {source, day, mist}
var _anim := {}
var _anim_tick := 0
var mist := false
var tile_palette_id := ""   # applied kesh palette (tamar_town, tamar_town_dusk, night_road)
var mist_layer: TileMapLayer
var _fog: Node2D
var _fog_tick := 0
var _fog_off := 0
var data_error := ""
## Test hook: treat this view as a release build (SYS_DATA_ERROR_01, no assert).
var treat_as_release := false
var inject_locked_path := ""

func is_release_build() -> bool:
	return treat_as_release or not OS.is_debug_build()

## Palettes this map actually opens. A miss/mismatch is SYS_DATA_ERROR_01 in release.
func locked_paths_for_map() -> PackedStringArray:
	var out := PackedStringArray()
	var pal := tile_palette_id
	if pal != "":
		var kesh := KESH_DIR.path_join(pal + ".hex")
		if LOCKED_HEX.has(kesh):
			out.append(kesh)
		var day_id := String(model.map.tile_palette) if model != null else ""
		if day_id != "" and day_id != pal:
			var src := KESH_DIR.path_join(day_id + ".hex")
			if LOCKED_HEX.has(src):
				out.append(src)
	var mp := String(model.map.mist_palette) if model != null else ""
	if mp != "":
		var dim := "res://assets/art/palettes/shared/%s.hex" % mp
		if LOCKED_HEX.has(dim):
			out.append(dim)
		var ramp := "res://assets/art/palettes/shared/mist_gray_ramp.hex"
		if dim != ramp and LOCKED_HEX.has(ramp):
			out.append(ramp)
	return out

func setup(m: FieldModel) -> void:
	model = m
	data_error = ""
	# Dusk is a tamar_town_dusk palette swap of the same tiles and indices. No tint, no shader (L4490).
	tile_palette_id = m.map.tile_palette_for(m.flags)
	var paths := locked_paths_for_map()
	if inject_locked_path != "":
		paths.append(inject_locked_path)
	for path in paths:
		var err := palette_hex_error(path)
		if err != "":
			data_error = err
			push_error(err)
			if not is_release_build():
				assert(false, err)
			return
	ground = _layer("Ground", m.map.ground_sheet, m.map.ground)
	objects = _layer("Objects", m.map.objects_sheet, m.map.objects_for(m.flags))
	_setup_mist()
	for n in m.map.npcs:
		var s := _make_npc_sprite(n)
		s.name = String(n.id)
		s.position = _sprite_pos(Vector2(n.cell * _mt()))
		s.visible = m.map.npc_present(n, m.flags)
		add_child(s)
		npc_nodes[n.id] = s
		if _npc_anim.has(String(n.id)):
			_apply_npc_frame(s, _npc_anim[String(n.id)].anim, m.map.npc_facing(n, m.flags), false, 0)
	edric = Sprite2D.new()
	edric.name = "Edric"
	edric.centered = false
	if ResourceLoader.exists(EDRIC_SHEET) and FileAccess.file_exists(EDRIC_ANIM):
		edric.texture = load(EDRIC_SHEET)
		edric.region_enabled = true
		_anim = JSON.parse_string(FileAccess.get_file_as_string(EDRIC_ANIM))
	else:
		edric.texture = _graybox_tex(Vector2i(16, 24))
	add_child(edric)
	_update()

func _mt() -> int:
	return DataTables.int_of(FieldModel.RULES, "METATILE_PX")

func _sprite_pos(cell_px: Vector2) -> Vector2:
	return cell_px - Vector2(0, DataTables.int_of(FieldModel.RULES, "FIELD_SPRITE_FOOT_OFFSET_Y"))

func _npc_walk_ticks() -> int:
	return DataTables.int_of(FieldModel.RULES, "NPC_WALK_TICKS_PER_FRAME")

func _make_npc_sprite(n: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	var sprite_id := String(n.get("sprite", ""))
	var sheet := NPC_DIR.path_join(sprite_id + ".png")
	var anim_path := NPC_DIR.path_join(sprite_id + ".anim.json")
	if ResourceLoader.exists(sheet) and FileAccess.file_exists(anim_path):
		var tex: Texture2D = load(sheet)
		var pal := String(n.get("palette", sprite_id))
		tex = remap_palette(tex, sprite_id, pal)
		s.texture = tex
		s.region_enabled = true
		var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(anim_path))
		_npc_anim[String(n.id)] = {"anim": anim, "ticks": 0, "facing": String(n.get("facing", "down"))}
		_apply_npc_frame(s, anim, String(n.get("facing", "down")), false, 0)
	else:
		s.texture = _graybox_tex(Vector2i(16, 24))
	return s

## Remap a sprite sheet from its default hex palette to a named swap. Identity if the
## swap file is missing or is the default sheet palette.
static func remap_palette(tex: Texture2D, sprite_id: String, palette: String) -> Texture2D:
	if tex == null or palette == "" or palette == sprite_id or palette == sprite_id + "_stall_keeper":
		if palette == sprite_id or palette == "" or palette.ends_with("_stall_keeper"):
			var ident := PAL_DIR.path_join(palette + ".hex")
			if not FileAccess.file_exists(ident) or palette == sprite_id or palette.ends_with("_stall_keeper"):
				# still remap if dest exists and differs from default
				pass
	var src_path := PAL_DIR.path_join(sprite_id + ".hex")
	var dst_path := PAL_DIR.path_join(palette + ".hex")
	if not FileAccess.file_exists(src_path) or not FileAccess.file_exists(dst_path):
		return tex
	var src := _hex_colors(src_path)
	var dst := _hex_colors(dst_path)
	if src.size() == 0 or src.size() != dst.size() or src == dst:
		return tex
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	var lut := {}
	for i in src.size():
		lut[src[i]] = dst[i]
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var key := (int(round(c.r * 255.0)) << 16) | (int(round(c.g * 255.0)) << 8) | int(round(c.b * 255.0))
			if lut.has(key):
				var v: int = lut[key]
				img.set_pixel(x, y, Color8((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF, 255))
	return ImageTexture.create_from_image(img)

## Missing or hash-mismatched hash-locked palette. Empty string if the file is good.
static func palette_hex_error(path: String) -> String:
	if path == "":
		return "palette path is empty"
	if not FileAccess.file_exists(path):
		return "missing hash-locked palette: %s" % path
	if LOCKED_HEX.has(path):
		var got := FileAccess.get_sha256(path)
		var want: String = LOCKED_HEX[path]
		if got != want:
			return "palette hash mismatch: %s got %s want %s" % [path, got, want]
	return ""

## Remap a sheet from one .hex palette to another (same index order).
## No modulate or shader: this is a per-pixel swap onto an ImageTexture (Pass 11 / L4490).
## QC-053: a missing or hash-mismatched file is a hard error, not a silent day fallback.
static func remap_hex_file(tex: Texture2D, src_path: String, dst_path: String) -> Texture2D:
	if tex == null or src_path == "" or dst_path == "" or src_path == dst_path:
		return tex
	var err := palette_hex_error(src_path)
	if err == "":
		err = palette_hex_error(dst_path)
	if err != "":
		push_error(err)
		assert(false, err)
		return ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	var src := _hex_colors(src_path)
	var dst := _hex_colors(dst_path)
	if src.size() == 0 or src.size() != dst.size() or src == dst:
		return tex
	var img := tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	var lut := {}
	for i in src.size():
		lut[src[i]] = dst[i]
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var key := (int(round(c.r * 255.0)) << 16) | (int(round(c.g * 255.0)) << 8) | int(round(c.b * 255.0))
			if lut.has(key):
				var v: int = lut[key]
				img.set_pixel(x, y, Color8((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF, 255))
	return ImageTexture.create_from_image(img)

static func _hex_colors(path: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var s := line.strip_edges()
		if s.length() == 6 and s.is_valid_hex_number():
			out.append(s.hex_to_int())
	return out

func _apply_npc_frame(s: Sprite2D, anim: Dictionary, facing: String, walking: bool, tick: int) -> void:
	var key := ("walk_" if walking else "idle_") + facing
	var st: Dictionary = anim.states.get(key, {})
	if st.is_empty():
		return
	var frames: Array = st.frames
	var ticks: Array = st.ticks
	# NPC walk duration is data (PLACEHOLDER 16); idle keeps the sheet's 1-tick stands.
	if walking:
		var n := _npc_walk_ticks()
		var walk_ticks: Array = []
		for _i in frames.size():
			walk_ticks.append(n)
		ticks = walk_ticks
	var total := 0
	for t in ticks:
		total += int(t)
	var at := tick % maxi(total, 1)
	var fi := int(frames[0])
	for i in frames.size():
		at -= int(ticks[i])
		if at < 0:
			fi = int(frames[i])
			break
	var fw := int(anim.frame_size[0])
	var fh := int(anim.frame_size[1])
	s.region_rect = Rect2(fi * fw, 0, fw, fh)
	s.flip_h = bool(st.get("flip_h", false))

func _setup_mist() -> void:
	if model == null or model.map.mist.is_empty() or model.map.mist_sheet == "":
		return
	# Night uses the dim ramp (same indices, two steps darker). Do not go through the Kesh remap.
	mist_layer = _layer("Mist", model.map.mist_sheet, model.map.mist)
	var pal := String(model.map.mist_palette)
	if pal != "" and pal != "mist_gray_ramp":
		var src_hex := "res://assets/art/palettes/shared/mist_gray_ramp.hex"
		var dst_hex := "res://assets/art/palettes/shared/%s.hex" % pal
		var rec: Dictionary = _sources.get("Mist", {})
		var day: Texture2D = rec.get("day", null)
		if day != null:
			var remapped := remap_hex_file(day, src_hex, dst_hex)
			rec["day"] = remapped
			rec["source"].texture = remapped
			_sources["Mist"] = rec
	_setup_fog()

func _setup_fog() -> void:
	if model == null or model.map.mist_fog == "":
		return
	var path := model.map.mist_fog
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var pal := String(model.map.mist_palette)
	if pal != "" and pal != "mist_gray_ramp":
		tex = remap_hex_file(tex, "res://assets/art/palettes/shared/mist_gray_ramp.hex",
			"res://assets/art/palettes/shared/%s.hex" % pal)
	var fog := Node2D.new()
	fog.name = "MistFog"
	fog.z_index = 1
	fog.set_meta("tex", tex)
	fog.set_script(preload("res://src/field/mist_fog_overlay.gd"))
	# script sets tex/cores in setup below; if the script is missing we still add a stub.
	add_child(fog)
	_fog = fog
	if fog.has_method("configure"):
		var cores: Array = []
		for y in model.map.size.y:
			for x in model.map.size.x:
				if model.map.is_mist_core(Vector2i(x, y)):
					cores.append(Vector2i(x, y))
		fog.call("configure", tex, cores)
	_fog_tick = 0
	_fog_off = 0

func _layer(lname: String, meta_path: String, grid: Array) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.name = lname
	add_child(l)
	var tile := DataTables.int_of(FieldModel.RULES, "TILE_PX")
	var ts := TileSet.new()
	ts.tile_size = Vector2i(tile, tile)
	var src := TileSetAtlasSource.new()
	src.texture_region_size = Vector2i(tile, tile)
	var meta := {}
	var day: Texture2D
	var mist_tex: Texture2D
	if FileAccess.file_exists(meta_path):
		meta = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		var dir := meta_path.get_base_dir()
		var sheet_name := str(meta.get("sheet", ""))
		var day_path := dir.path_join(sheet_name)
		day = load(day_path) if sheet_name != "" and ResourceLoader.exists(day_path) else null
		var mist_name = meta.get("mist_sheet", "")
		if mist_name == null:
			mist_name = ""
		var mp := dir.path_join(str(mist_name))
		mist_tex = load(mp) if str(mist_name) != "" and ResourceLoader.exists(mp) else null
	if day == null:
		day = _graybox_tex(Vector2i(16 * tile, tile))   # gray-box sheet: every tile gray
		meta = {}
	# Same sheet and tile indices; remap colors when the map is at dusk.
	if tile_palette_id != "" and tile_palette_id != "tamar_town":
		var src_hex := KESH_DIR.path_join("tamar_town.hex")
		# Prefer the map's day palette id when set.
		var day_id := String(model.map.tile_palette) if model != null else "tamar_town"
		if day_id == "":
			day_id = "tamar_town"
		src_hex = KESH_DIR.path_join(day_id + ".hex")
		day = remap_hex_file(day, src_hex, KESH_DIR.path_join(tile_palette_id + ".hex"))
	src.texture = day
	var cols := day.get_width() / tile
	var rows := day.get_height() / tile
	for y in rows:
		for x in cols:
			src.create_tile(Vector2i(x, y))
	ts.add_source(src, 0)
	l.tile_set = ts
	_sources[lname] = {"source": src, "day": day, "mist": mist_tex if mist_tex else day}
	var mts: Dictionary = meta.get("metatiles", {})
	for y in grid.size():
		for x in grid[y].size():
			var name := String(grid[y][x])
			if name == "":
				continue
			var ids: Array = mts.get(name, [0, 0, 0, 0])
			for i in 4:
				var tid := int(ids[i])
				if (lname == "Objects" or lname == "Mist") and tid == 0:
					continue                     # index 0 / tile 0 = empty / colour key
				l.set_cell(Vector2i(x * 2 + i % 2, y * 2 + i / 2), 0, Vector2i(tid % cols, tid / cols))
	return l

## Mist redraw: same layout and tile IDs, different texture (Pass 11 §3 ruling).
func set_mist(on: bool) -> void:
	mist = on
	for k in _sources:
		_sources[k].source.texture = _sources[k].mist if on else _sources[k].day

func _physics_process(_d: float) -> void:
	if _fog != null and is_instance_valid(_fog):
		_fog_tick += 1
		# 1 px east every 16 frames (Pass 11 §3 / bible 8dd1a6aa).
		if _fog_tick % 16 == 0:
			_fog_off = (_fog_off + 1) % 32
			if _fog.has_method("set_drift"):
				_fog.call("set_drift", _fog_off)
	_update()

func _update() -> void:
	if model == null:
		return
	# Horizontal follow on maps wider than the 256 px field (caravan road is 3 screens).
	# The map is 14 metatiles tall = 224 px, so there is no vertical scroll.
	var mt := _mt()
	var view_w := 256
	var map_w: int = model.map.size.x * mt
	var focus := int(round(model.pixel_pos().x + mt * 0.5))
	position.x = -float(clampi(focus - view_w / 2, 0, maxi(0, map_w - view_w)))
	position.y = 0.0
	edric.position = _sprite_pos(model.pixel_pos())
	_anim_tick += 1
	_update_edric()
	for n in model.map.npcs:
		var id := String(n.id)
		if npc_nodes.has(id):
			npc_nodes[id].visible = model.map.npc_present(n, model.flags)
		if not npc_nodes.has(id) or not _npc_anim.has(id):
			continue
		var rec: Dictionary = _npc_anim[id]
		rec.ticks = int(rec.ticks) + 1
		_apply_npc_frame(npc_nodes[id], rec.anim, model.map.npc_facing(n, model.flags), false, int(rec.ticks))

func _update_edric() -> void:
	if _anim.is_empty():
		return
	var st: Dictionary = _anim.states.get(("walk_" if model.moving else "idle_") + String(model.facing), {})
	if st.is_empty():
		return
	var frames: Array = st.frames
	var ticks: Array = st.ticks
	var total := 0
	for t in ticks:
		total += int(t)
	var at := _anim_tick % maxi(total, 1)
	var fi := int(frames[0])
	for i in frames.size():
		at -= int(ticks[i])
		if at < 0:
			fi = int(frames[i])
			break
	var fw := int(_anim.frame_size[0])
	var fh := int(_anim.frame_size[1])
	edric.region_rect = Rect2(fi * fw, 0, fw, fh)
	edric.flip_h = bool(st.get("flip_h", false))

static func _graybox_tex(sz: Vector2i) -> Texture2D:
	var img := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	img.fill(GRAY)
	return ImageTexture.create_from_image(img)

static func _graybox_sprite(sz: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture = _graybox_tex(sz)
	return s
