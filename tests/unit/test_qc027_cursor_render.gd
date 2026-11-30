extends TestCase
## QC-027 render check: every animation frame stamps all four brackets with visible
## (non-transparent) pixels, pixel-matched to a mirror of the source tile. The sheet
## itself is not edited. Headless-safe: composites the same pre-flipped frames _draw_cursor
## blits (the dummy renderer cannot read a SubViewport texture).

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
			if img.get_pixel(x, y).a > 0.01:
				n += 1
	return n

func _pixels_match(got: Image, expect: Image, dest: Vector2i, label: String) -> void:
	eq(got.get_size(), Vector2i(8, 8), "%s tile size" % label)
	eq(expect.get_size(), Vector2i(8, 8), "%s expect size" % label)
	for y in 8:
		for x in 8:
			var a := got.get_pixel(x, y)
			var b := expect.get_pixel(x, y)
			eq(a, b, "%s pixel %d,%d" % [label, x, y])
			# dest in the composite must match too (checked by the caller via blit)

func test_all_four_brackets_render_on_every_frame() -> void:
	# art is byte-identical to the locked Pixel Art delivery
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
			var base := sheet.get_region(Rect2i(8 * frame, 0, 8, 8))
			check(_opaque_in(base, Rect2i(0, 0, 8, 8)) > 0, "source frame %d has ink" % frame)
			var comp := bv.cursor_composite_image(frame)
			eq(comp.get_size(), Vector2i(256, 224))
			for t in bv.cursor_tiles():
				var r: Rect2i = dests[t.corner]
				var n := _opaque_in(comp, r)
				check(n > 0, "%s frame %d %s has non-transparent pixels (got %d)" % [case.name, frame, t.corner, n])
				var expect := _mirror(base, t.flip_h, t.flip_v)
				var got := bv.cursor_frame_image(frame, t.corner)
				check(got != null, "%s frame %d %s pre-flipped frame exists" % [case.name, frame, t.corner])
				if got.get_format() != Image.FORMAT_RGBA8:
					got.convert(Image.FORMAT_RGBA8)
				_pixels_match(got, expect, r.position, "%s f%d %s" % [case.name, frame, t.corner])
				# the composite at the dest origin is that same tile
				for y in 8:
					for x in 8:
						eq(comp.get_pixel(r.position.x + x, r.position.y + y), expect.get_pixel(x, y),
							"%s f%d %s composite %d,%d" % [case.name, frame, t.corner, x, y])
		bv.free()
