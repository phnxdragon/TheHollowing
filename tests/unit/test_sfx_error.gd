extends TestCase
## sfx_error (M1-22, SL QA 11:12 PT, md5 529dcd88) plays on CONFIRM of a greyed row.

func _road(seed: int = 7) -> BattleModel:
	var rng := Pcg32.new()
	rng.seed_with(seed, 0x4650)
	return BattleModel.new("ROAD_TUTORIAL", rng)

func _view(m: BattleModel) -> BattleView:
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv

func _ga() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameAudio")

func test_confirm_of_greyed_call_run_and_zero_charge_plays_error_and_does_nothing() -> void:
	var m := _road()
	var bv := _view(m)
	var ga := _ga()
	check(ga != null)
	var hp := int(m.enemies[0].hp)
	ga.last_sfx = ""
	bv.cursor = 2
	bv._confirm_command(2)   # CALL
	eq(ga.last_sfx, "SFX_ERROR")
	eq(bv.phase, BattleView.PHASE_COMMAND)
	eq(int(m.enemies[0].hp), hp)
	ga.last_sfx = ""
	bv.cursor = 4
	bv._confirm_command(4)   # RUN, blocked in a scripted fight
	eq(ga.last_sfx, "SFX_ERROR")
	eq(bv.phase, BattleView.PHASE_COMMAND)
	m._set_charge(1, 0)
	ga.last_sfx = ""
	bv.confirm_spell(0)      # STONE    0/2
	eq(ga.last_sfx, "SFX_ERROR")
	eq(int(m.enemies[0].hp), hp)
	eq(m.charge_of(1), 0, "no underflow")
	eq(String(m.spell_entries()[0].text), "STONE    0/2")
	bv.free()

func test_confirm_of_greyed_bedroll_plays_error() -> void:
	var entries: Array = MenuFormat.battle_item_entries([["BEDROLL", 1], ["DRAUGHT", 2]])
	eq(String(entries[0].id), "BEDROLL")
	eq(entries[0].enabled, false)
	eq(entries[1].enabled, true)
	var bv := _view(_road())
	var ga := _ga()
	ga.last_sfx = ""
	eq(bv.confirm_item_entry(entries[0]), false)
	eq(ga.last_sfx, "SFX_ERROR")
	ga.last_sfx = ""
	eq(bv.confirm_item_entry(entries[1]), true)
	eq(ga.last_sfx, "")
	bv.free()

func test_greyed_page_buttons_deny() -> void:
	var c := ThumbColumn.new()
	c.set_items(3, 0)
	eq(c.can_page_l(), false)
	eq(c.can_page_r(), false)
	eq(c.tap_footer(0), {"deny": true, "action": &"page_l"})
	eq(c.tap_footer(1), {"deny": true, "action": &"page_r"})

func test_qc008_target_highlight_and_item_party_column() -> void:
	var m := _road()
	var bv := _view(m)
	# FIGHT: highlight the selected enemy; tap rules unchanged.
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_kind, "enemy")
	var r := bv.target_highlight_rect()
	eq(bv.tap_frame_rect(), BattleView.enemy_tap_frame(m.formation, bv.target_index + 1))
	eq(r, bv.tap_frame_rect().grow(BattleView.CURSOR_OUTSET))
	check(r.size != Vector2i.ZERO)
	# KO is still untappable (existing enemy_index_at); highlight stays on a living foe.
	eq(bv.apply_enemy_tap(bv.target_index), &"confirm")
	bv._cancel_target()
	# ITEM: side column is EDRIC, three empty party slots, no ALL (DRAUGHT is 1 ally, L3929).
	# Isolated BattleModel starts with 0 DRAUGHTs (QC-026); seed the bag so ITEM is enabled.
	m.draughts = 1
	var item_i := -1
	var cmds: Array = m.commands()
	for i in cmds.size():
		if String(cmds[i].id) == "ITEM":
			item_i = i
			break
	check(item_i >= 0)
	bv._confirm_command(item_i)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_kind, "party")
	eq(bv.labels(), PackedStringArray(["EDRIC", "", "", "", ""]))
	eq(bv.tap_frame_rect(), BattleView.PARTY_TAP_FRAME)
	eq(bv.target_highlight_rect(), BattleView.PARTY_TAP_FRAME.grow(BattleView.CURSOR_OUTSET))
	bv.free()

func test_qc010_touch_column_keeps_row_labels() -> void:
	var touch := TouchLayer.new()
	touch.set_items(PackedStringArray(["FIGHT", "SPELL", "CALL", "ITEM", "RUN"]), 0)
	eq(touch.labels, PackedStringArray(["FIGHT", "SPELL", "CALL", "ITEM", "RUN"]))
	# Integer scale: 8*(s+1) <= 56 and 8*5*(s+1) <= 200 => s = 5.
	eq(DevFont.fit_scale("FIGHT", 200, 56), 5)
	touch.free()
