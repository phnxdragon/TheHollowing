## M1-11 field view: two TileMapLayers (ground opaque; objects with index 0 transparent, Pass 11 §3),
## Edric (art rev 3 PLACEHOLDER, 16x24) and NPCs. Mist = texture swap on the same tile IDs.
## Gray-box only where an asset is missing. Reads a FieldModel; never reads input.
class_name FieldView
extends Node2D

const GRAY := Color(0.45, 0.45, 0.48)
const EDRIC_SHEET := "res://assets/art/sprites/field/edric.png"
const EDRIC_ANIM := "res://assets/art/sprites/field/edric.anim.json"

var model: FieldModel
var ground: TileMapLayer
var objects: TileMapLayer
var edric: Sprite2D
var npc_nodes := {}
var _sources := {}       # layer name -> {source, day, mist}
var _anim := {}
var _anim_tick := 0
var mist := false

func setup(m: FieldModel) -> void:
	model = m
	ground = _layer("Ground", m.map.ground_sheet, m.map.ground)
	objects = _layer("Objects", m.map.objects_sheet, m.map.objects)
	for n in m.map.npcs:
		var s := _graybox_sprite(Vector2i(16, 24))      # no NPC art yet: gray-box
		s.name = String(n.id)
		s.position = _sprite_pos(Vector2(n.cell * _mt()))
		add_child(s)
		npc_nodes[n.id] = s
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
		day = load(dir.path_join(String(meta.sheet))) if ResourceLoader.exists(dir.path_join(String(meta.sheet))) else null
		var mp := dir.path_join(String(meta.get("mist_sheet", "")))
		mist_tex = load(mp) if meta.has("mist_sheet") and ResourceLoader.exists(mp) else null
	if day == null:
		day = _graybox_tex(Vector2i(16 * tile, tile))   # gray-box sheet: every tile gray
		meta = {}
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
				if lname == "Objects" and tid == 0:
					continue                     # index 0 / tile 0 = empty on the object layer
				l.set_cell(Vector2i(x * 2 + i % 2, y * 2 + i / 2), 0, Vector2i(tid % cols, tid / cols))
	return l

## Mist redraw: same layout and tile IDs, different texture (Pass 11 §3 ruling).
func set_mist(on: bool) -> void:
	mist = on
	for k in _sources:
		_sources[k].source.texture = _sources[k].mist if on else _sources[k].day

func _process(_d: float) -> void:
	_update()

func _update() -> void:
	if model == null:
		return
	edric.position = _sprite_pos(model.pixel_pos())
	if _anim.is_empty():
		return
	_anim_tick += 1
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
