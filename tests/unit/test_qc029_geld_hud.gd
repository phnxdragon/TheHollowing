extends TestCase
## QC-029 / SG-15 (bible 0678f6a9): the GELD counter shows on every device with the same
## content ("GELD" / amount, 8×8, no taps). With no touch bar it is drawn top-right inside
## the 256×224 frame at an 8 px inset (PLACEHOLDER, UI/UX to confirm).

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "TAMAR_DEV")
	return [world, s]

func _open(s: PlaySession) -> void:
	s.open_shop("TAMAR_STALL")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})

func _free(pair: Array) -> void:
	var s: PlaySession = pair[1]
	var world: Node = pair[0]
	if s != null and is_instance_valid(s):
		if s.shop_view != null:
			s.shop_view.free()
			s.shop_view = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func test_inset_is_placeholder_8() -> void:
	eq(ShopView.geld_inset(), 8)
	eq(DataTables.row("res://data/ui/menu_rules.csv", "SHOP_GELD_INSET").status, "PLACEHOLDER")
	eq(int(MenuFormat.rule("SHOP_GELD_INSET")), 8)

func test_frame_layout_is_top_right_same_content() -> void:
	var g: Dictionary = ShopView.frame_geld_layout(50)
	eq(g["lines"], PackedStringArray(["GELD", "50"]))
	eq(int(g["inset"]), 8)
	eq(int(g["right"]), 248, "256 - 8")
	eq(g["geld_pos"], Vector2i(216, 8), "GELD (4*8) right-aligned to 248, y = inset")
	eq(g["amount_pos"], Vector2i(232, 16), "50 (2*8) right-aligned, one row below")
	# cap width
	var cap: Dictionary = ShopView.frame_geld_layout(9_999_999)
	eq(cap["lines"][1], "999999")
	eq(cap["amount_pos"], Vector2i(200, 16), "6 glyphs right-aligned to 248")
	# stays inside the frame
	check(g["geld_pos"].x >= 8 and g["amount_pos"].x >= 8)
	check(g["geld_pos"].y >= 8 and g["amount_pos"].y + 8 <= 224)

func test_key_pad_shop_draws_in_frame_geld() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	check(s.touch == null, "unit sessions have no touch bar")
	_open(s)
	check(s.shop_view != null)
	check(s.shop_view.show_frame_geld, "no touch bar: GELD is inside the frame")
	eq(s.shop_view.model.geld, 50)
	var g: Dictionary = ShopView.frame_geld_layout(s.shop_view.model.geld)
	eq(g["lines"], ShopModel.geld_lines(50))
	eq(g["amount_pos"], Vector2i(232, 16))
	_free(pair)

func test_content_matches_touch_hud_helper() -> void:
	# Same strings the side-bar drawer uses; only the placement (frame vs bar) differs.
	eq(ShopModel.geld_lines(50), PackedStringArray(["GELD", "50"]))
	eq(ShopView.frame_geld_layout(50)["lines"], ShopModel.geld_lines(50))
