extends TestCase
## QC-008 placement/logic (bible c200bdd3; UI/UX 12:10 PT). Cursor
## rev b art (e8c9d2b6 / a5b3f831) is imported; brackets sit 1 px outside the tap frame.

func _view(formation: String) -> BattleView:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var bv := BattleView.new()
	bv.setup(BattleModel.new(formation, rng))
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv

func test_tap_frames_match_the_12_10_placement() -> void:
	eq(BattleView.enemy_rect("ROAD_TUTORIAL", 1), Rect2i(32, 80, 32, 32))
	eq(BattleView.enemy_tap_frame("ROAD_TUTORIAL", 1), Rect2i(30, 78, 36, 36))
	eq(BattleView.enemy_tap_frame("ROAD_TUTORIAL", 2), Rect2i(94, 78, 36, 36))
	eq(BattleView.enemy_rect("WARDEN_FIGHT", 1), Rect2i(48, 64, 64, 64))
	eq(BattleView.enemy_tap_frame("WARDEN_FIGHT", 1), Rect2i(48, 64, 64, 64), "boss: no padding")
	eq(BattleView.PARTY_TAP_FRAME, Rect2i(204, 7, 33, 33))

func test_target_step_shows_a_cursor_and_party_column() -> void:
	var bv := _view("ROAD_TUTORIAL")
	eq(bv.target_highlight_rect(), Rect2i(), "no cursor off the target step")
	bv._confirm_command(0)  # FIGHT
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_kind, "enemy")
	eq(bv.tap_frame_rect(), Rect2i(30, 78, 36, 36))
	eq(bv.target_highlight_rect(), Rect2i(29, 77, 38, 38), "brackets sit 1 px outside the tap frame")
	check(bv.command_box_lines()[0].cursor == false, "command > is hidden while targeting")
	bv._cancel_target()
	# ITEM: party column lists Edric on row 1; rows 2–4 empty; row 5 empty (1 ally).
	# Isolated BattleModel starts with 0 DRAUGHTs (QC-026); seed the bag so ITEM is enabled.
	bv.model.draughts = 1
	var item_i := -1
	for i in bv.model.commands().size():
		if String(bv.model.commands()[i].id) == "ITEM":
			item_i = i
			break
	bv._confirm_command(item_i)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_kind, "party")
	eq(bv.labels(), PackedStringArray(["EDRIC", "", "", "", ""]))
	eq(bv.tap_frame_rect(), Rect2i(204, 7, 33, 33))
	eq(bv.target_highlight_rect(), Rect2i(203, 6, 35, 35))
	bv.free()

func test_warden_cursor_uses_the_unpadded_tap_frame() -> void:
	var bv := _view("WARDEN_FIGHT")
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.tap_frame_rect(), Rect2i(48, 64, 64, 64))
	eq(bv.target_highlight_rect(), Rect2i(47, 63, 66, 66))
	bv.free()

func _tiles(bv: BattleView) -> Dictionary:
	var out := {}
	for t in bv.cursor_tiles():
		out[String(t.corner)] = t
	return out

func test_rev_b_tiles_match_the_json_examples() -> void:
	var path := "res://assets/art/ui/target_cursor.png"
	check(ResourceLoader.exists(path))
	eq(FileAccess.get_md5(path), "aa5dcffa6aa2fd1c3c810d7c24378d9a")
	eq(FileAccess.get_sha256(path), "e8c9d2b6279d14f8c204ecfe475e7b571c9a4f7fd71edd568c2178da15cce6b1")
	eq(FileAccess.get_sha256("res://assets/art/ui/target_cursor.json"),
		"a5b3f83193abd82c8c9c23c314d3e5b1a6468797c3cf2afd2c4e2af536d1fb48")
	var bv := _view("ROAD_TUTORIAL")
	bv._confirm_command(0)
	var t := _tiles(bv)
	eq(t["tl"].pos, Vector2i(26, 74))
	eq(t["tr"].pos, Vector2i(62, 74))
	eq(t["bl"].pos, Vector2i(26, 110))
	eq(t["br"].pos, Vector2i(62, 110))
	eq(t["tl"].flip_h, false)
	eq(t["tr"].flip_h, true)
	eq(t["bl"].flip_v, true)
	eq(t["br"].flip_h, true)
	eq(t["br"].flip_v, true)
	# frame 2 ('out') is a different 8x8 in the same tile origin (1 px outward is in the art)
	eq(bv.cursor_frame(0), 0)
	eq(bv.cursor_frame(7), 0)
	eq(bv.cursor_frame(8), 1)
	eq(bv.cursor_frame(15), 1)
	eq(bv.cursor_frame(16), 0)
	bv._tick_cursor()           # target appears: tick 0, frame 'rest'
	eq(bv.cursor_ticks, 0)
	eq(bv.cursor_frame(), 0)
	for i in 8:
		bv._tick_cursor()
	eq(bv.cursor_frame(), 1, "toggles after 8 ticks")
	for i in 8:
		bv._tick_cursor()
	eq(bv.cursor_frame(), 0)
	# party
	bv._cancel_target()
	bv.model.draughts = 1
	var item_i := -1
	for i in bv.model.commands().size():
		if String(bv.model.commands()[i].id) == "ITEM":
			item_i = i
			break
	bv._confirm_command(item_i)
	t = _tiles(bv)
	eq(t["tl"].pos, Vector2i(200, 3))
	eq(t["tr"].pos, Vector2i(233, 3))
	eq(t["bl"].pos, Vector2i(200, 36))
	eq(t["br"].pos, Vector2i(233, 36))
	bv.free()
	bv = _view("WARDEN_FIGHT")
	bv._confirm_command(0)
	t = _tiles(bv)
	eq(t["tl"].pos, Vector2i(44, 60))
	eq(t["tr"].pos, Vector2i(108, 60))
	eq(t["bl"].pos, Vector2i(44, 124))
	eq(t["br"].pos, Vector2i(108, 124))
	bv.free()
