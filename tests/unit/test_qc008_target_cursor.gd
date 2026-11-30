extends TestCase
## QC-008 placement/logic (bible c200bdd3; UI/UX 12:10 PT). Rev b cursor art is
## not imported here: a PLACEHOLDER outline sits 1 px outside the tap frame.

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
