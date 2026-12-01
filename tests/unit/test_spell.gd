extends TestCase
## SPELL submenu: Edric's Lv 1 STONE / BRACE (Pass 6 §1, Pass 12 §2, L4174, L4335).


func _road(seed: int = 7) -> BattleModel:
	var rng := Pcg32.new()
	rng.seed_with(seed, 0x4650)
	return BattleModel.new("ROAD_TUTORIAL", rng)


func _view(m: BattleModel) -> BattleView:
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv


func test_commands_are_five_rows_with_spell_and_greyed_call() -> void:
	var m := _road()
	var ids := m.commands().map(func(c): return c.id)
	eq(ids, ["FIGHT", "SPELL", "CALL", "ITEM", "RUN"])
	eq(m.commands()[1].enabled, true)
	eq(m.commands()[2].enabled, false, "CALL is greyed: no companion in M1")
	eq(m.commands()[4].enabled, false, "RUN greyed in a scripted fight")


func test_spell_rows_use_c2_charge_format() -> void:
	var m := _road()
	eq(m.charge_of(1), 2)
	eq(m._charge_max(1), 2)
	var rows: Array = m.spell_entries()
	eq(rows.size(), 2)
	eq(String(rows[0].id), "STONE")
	eq(String(rows[0].text), "STONE    2/2")
	eq(String(rows[1].id), "BRACE")
	eq(String(rows[1].text), "BRACE    2/2")
	eq(rows[0].enabled, true)


func test_stone_hits_dunerat_at_x1_and_decrements_the_shared_pool() -> void:
	var m := _road()
	# DUNERAT weak Water / resist Fire: Earth is ×1 (L4174 / enemies.csv).
	eq(m._element_mul("EARTH", m.enemies[0]), Vector2i(1, 1))
	var hp := int(m.enemies[0].hp)
	var pre := m.spell_damage_before_variance("STONE", m.enemies[0])
	# base = floor(15 × (Mag 7 + Lv 3) ÷ 10) = 15; MDef 1 → floor(15×100/101) = 14.
	eq(m.innate_base(1), 15)
	eq(pre, 14)
	m.play_round("STONE", 0)
	eq(m.charge_of(1), 1, "STONE and BRACE share the Lv 1 pool")
	eq(String(m.spell_entries()[0].text), "STONE    1/2")
	eq(String(m.spell_entries()[1].text), "BRACE    1/2")
	var stone := {}
	for e in m.log:
		if String(e.get("what", "")) == "stone":
			stone = e
			break
	check(not stone.is_empty(), "STONE was logged")
	eq(int(m.enemies[0].hp), maxi(0, hp - int(stone.value)), "log matches HP")


func test_stone_is_about_28_on_the_warden_before_variance() -> void:
	# L4174: STONE (×2 weak) does about 28. Pre-variance is exactly 28.
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("WARDEN_FIGHT", rng)
	eq(String(m.enemy.weak).to_upper(), "EARTH")
	eq(m.spell_damage_before_variance("STONE", m.enemy), 28)


func test_brace_raises_def_for_three_rounds() -> void:
	var m := _road()
	var bare := m.party_defense()
	m.play_round("BRACE")
	eq(m.charge_of(1), 1)
	eq(m.brace_rounds, 2, "end of the cast round consumes one of the 3 ticks")
	eq(m.party_defense(), bare * 130 / 100)
	eq(String(m.log[0].what), "brace")
	# Two more full rounds: still up after the next, gone after the third tick.
	m.play_round("FIGHT", 1)
	eq(m.brace_rounds, 1)
	check(m.party_defense() > bare)
	m.play_round("FIGHT", 1)
	eq(m.brace_rounds, 0)
	eq(m.party_defense(), bare, "expires after 3 end-of-round ticks")


func test_zero_charges_disables_the_row_and_does_not_cast() -> void:
	var m := _road()
	m._set_charge(1, 0)
	var rows: Array = m.spell_entries()
	eq(rows[0].enabled, false)
	eq(String(rows[0].text), "STONE    0/2")
	var hp := int(m.enemies[0].hp)
	m.play_round("STONE", 0)
	eq(m.charge_of(1), 0, "no underflow")
	eq(int(m.enemies[0].hp), hp)
	for e in m.log:
		check(String(e.get("what", "")) != "stone", "STONE did not fire")
	m.play_round("BRACE")
	eq(m.brace_rounds, 0)
	for e in m.log:
		check(String(e.get("what", "")) != "brace", "BRACE did not fire")


func test_spell_submenu_cancel_returns_and_stone_targets() -> void:
	var m := _road()
	var bv := _view(m)
	# SPELL is row 1.
	bv._confirm_command(1)
	eq(bv.phase, BattleView.PHASE_SPELL)
	eq(bv.labels()[0], "STONE    2/2")
	bv.cancel_spell()
	eq(bv.phase, BattleView.PHASE_COMMAND)
	# Re-open, confirm STONE: enemy target, then CANCEL returns to the list.
	bv._confirm_command(1)
	bv.confirm_spell(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.pending_cmd, "STONE")
	bv._cancel_target()
	eq(bv.phase, BattleView.PHASE_SPELL, "CANCEL from STONE targeting returns to SPELL")
	# BRACE (self) casts with no target step.
	bv.confirm_spell(1)
	eq(m.brace_rounds > 0, true)
	eq(bv.phase, BattleView.PHASE_COMMAND)
	bv.free()


func test_soft_loss_refill_restores_the_shared_pool() -> void:
	# PlaySession.mp_charges is shared; a soft-loss _refill_party restores the cap.
	var s := PlaySession.new()
	s._init_party()
	eq(s.mp_charges[0], 2)
	s.mp_charges[0] = 0
	s._refill_party()
	eq(s.mp_charges[0], 2)
	s.free()


func test_spell_menu_opens_on_first_live_row() -> void:
	# SG-39: when earlier spell rows are greyed, the cursor opens on the first live row.
	# STONE and BRACE share a pool in M1, so this uses the test hook.
	var m := _road()
	m.spell_entries_override = [
		{"id": "STONE", "spell_level": 1, "element": "EARTH", "target": "enemy", "text": "STONE    0/2", "enabled": false},
		{"id": "BRACE", "spell_level": 1, "element": "EARTH", "target": "self", "text": "BRACE    2/2", "enabled": true},
	]
	var bv := _view(m)
	bv._confirm_command(1)  # SPELL
	eq(bv.phase, BattleView.PHASE_SPELL)
	eq(bv.spell_cursor, 1, "opens on the first live spell row, not 0")
	# Forcing the cursor to 0 would fail this test.
	bv.free()
