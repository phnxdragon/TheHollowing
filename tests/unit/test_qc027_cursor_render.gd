extends TestCase
## QC-027 render check: rasterize the dest/src/flip calls `_draw_cursor` actually issues
## (not the pre-flipped cache or a hand-built composite). A negative source-region flip
## that starts outside the texture draws nothing, so BL/BR and TR-on-out must fail this.

const SHEET := "res://assets/art/ui/target_cursor.png"
const SHEET_MD5 := "aa5dcffa6aa2fd1c3c810d7c24378d9a"

func _view(formation: String) -> BattleView:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var bv := BattleView.new()
	bv.setup(BattleModel.new(formation, rng))
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv

func _sheet() -> Image:
	var tex: Texture2D = load(SHEET)
	var img: Image = tex.get_image() if tex else null
	if img == null:
		img = Image.new()
		eq(img.load(SHEET), OK)
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img

func _mirror(src: Image, flip_h: bool, flip_v: bool) -> Image:
	var im := src.duplicate()
	if flip_h:
		im.flip_x()
	if flip_v:
		im.flip_y()
	return im

func _opaque_in(img: Image, r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var px := img.get_pixel(x, y)
			if px.a > 0.01 or px.r + px.g + px.b > 0.01:
				n += 1
	return n

## Rasterize issued draw_texture_rect_region calls. A src whose origin sits outside the
## texture (the old negative-source flip) contributes no pixels, matching the GPU path.
func _rasterize(calls: Array, canvas: Vector2i = IntegerScaler.BASE) -> Image:
	var img := Image.create(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for c in calls:
		var tex: Image = c.get("image", null)
		if tex == null:
			continue
		if tex.get_format() != Image.FORMAT_RGBA8:
			tex.convert(Image.FORMAT_RGBA8)
		var src: Rect2 = c["src"]
		var dest: Rect2 = c["dest"]
		var flip_h := bool(c.get("flip_h", false))
		var flip_v := bool(c.get("flip_v", false))
		if flip_h:
			src.position.x += src.size.x
			src.size.x = -src.size.x
		if flip_v:
			src.position.y += src.size.y
			src.size.y = -src.size.y
		var tw := tex.get_width()
		var th := tex.get_height()
		# Origin outside the texture: Godot issues no fragments (QC-027 TR-out / BL / BR).
		if src.position.x < 0.0 or src.position.y < 0.0 or src.position.x >= tw or src.position.y >= th:
			continue
		var dw := dest.size.x
		var dh := dest.size.y
		if dw == 0.0 or dh == 0.0:
			continue
		var abs_w := int(abs(dw))
		var abs_h := int(abs(dh))
		for j in abs_h:
			for i in abs_w:
				var u := (i + 0.5) / abs_w
				var v := (j + 0.5) / abs_h
				var sx := src.position.x + src.size.x * u
				var sy := src.position.y + src.size.y * v
				var ix := int(floor(sx))
				var iy := int(floor(sy))
				if ix < 0 or iy < 0 or ix >= tw or iy >= th:
					continue
				var dx := int(dest.position.x) + (i if dw > 0.0 else abs_w - 1 - i)
				var dy := int(dest.position.y) + (j if dh > 0.0 else abs_h - 1 - j)
				if dx < 0 or dy < 0 or dx >= canvas.x or dy >= canvas.y:
					continue
				img.set_pixel(dx, dy, tex.get_pixel(ix, iy))
	return img

func test_all_four_brackets_render_on_every_frame() -> void:
	eq(FileAccess.get_md5(SHEET), SHEET_MD5, "cursor png must not be edited")
	var sheet := _sheet()
	eq(sheet.get_size(), Vector2i(16, 8))

	var cases := [
		{"formation": "ROAD_TUTORIAL", "item": false, "name": "dunerat1"},
		{"formation": "WARDEN_FIGHT", "item": false, "name": "warden"},
		{"formation": "WARDEN_FIGHT", "item": true, "name": "party"},
	]
	for case in cases:
		var bv := _view(String(case.formation))
		if case.item:
			bv.model.draughts = 1
			var item_i := -1
			for i in bv.model.commands().size():
				if String(bv.model.commands()[i].id) == "ITEM":
					item_i = i
					break
			bv._confirm_command(item_i)
		else:
			bv._confirm_command(0)
		var dests: Dictionary = bv.cursor_dest_rects()
		eq(dests.size(), 4, String(case.name))
		for frame in 2:
			bv.cursor_ticks = 0 if frame == 0 else 8
			eq(bv.cursor_frame(), frame, "%s cursor_ticks select frame %d" % [case.name, frame])
			bv._draw_cursor()
			var log: Array = bv.cursor_draw_log()
			eq(log.size(), 4, "%s frame %d issued 4 blits" % [case.name, frame])
			var comp := _rasterize(log)
			var base := sheet.get_region(Rect2i(8 * frame, 0, 8, 8))
			check(_opaque_in(base, Rect2i(0, 0, 8, 8)) > 0, "source frame %d has ink" % frame)
			var tiles: Array = bv.cursor_tiles()
			for ti in tiles.size():
				var t: Dictionary = tiles[ti]
				var issued: Dictionary = log[ti]
				eq(Rect2i(issued["dest"]), dests[t.corner], "%s f%d %s dest is the tile origin" % [case.name, frame, t.corner])
				var r: Rect2i = dests[t.corner]
				var n := _opaque_in(comp, r)
				check(n > 0, "%s frame %d %s has non-transparent pixels from issued draws (got %d)" % [case.name, frame, t.corner, n])
				var expect := _mirror(base, t.flip_h, t.flip_v)
				for y in 8:
					for x in 8:
						eq(comp.get_pixel(r.position.x + x, r.position.y + y), expect.get_pixel(x, y),
							"%s f%d %s issued %d,%d" % [case.name, frame, t.corner, x, y])
		bv.free()
