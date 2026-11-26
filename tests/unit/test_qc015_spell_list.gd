extends TestCase
## QC-015: PHASE_SPELL draws spell_entries() in the command box (STONE/BRACE,
## C2 charge format, 0-charge rows greyed).

func _road() -> BattleModel:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	return BattleModel.new("ROAD_TUTORIAL", rng)

func _view(m: BattleModel) -> BattleView:
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv

func test_spell_phase_draws_stone_and_brace_with_charges() -> void:
	var m := _road()
	var bv := _view(m)
	eq(bv.command_box_lines().size(), 5, "command list while in PHASE_COMMAND")
	bv.phase = BattleView.PHASE_SPELL
	bv.spell_cursor = 0
	var lines: Array = bv.command_box_lines()
	eq(lines.size(), 2)
	eq(String(lines[0].text), "STONE    2/2")
	eq(String(lines[1].text), "BRACE    2/2")
	eq(lines[0].enabled, true)
	eq(lines[1].enabled, true)
	check(lines[0].y != lines[1].y, "each spell has its own line")
	eq(lines[0].cursor, true)
	eq(lines[1].cursor, false)
	bv.free()

func test_zero_charge_spell_rows_are_greyed() -> void:
	var m := _road()
	m._set_charge(1, 0)
	var bv := _view(m)
	bv.phase = BattleView.PHASE_SPELL
	var lines: Array = bv.command_box_lines()
	eq(lines.size(), 2)
	eq(String(lines[0].text), "STONE    0/2")
	eq(String(lines[1].text), "BRACE    0/2")
	eq(lines[0].enabled, false)
	eq(lines[1].enabled, false)
	bv.free()
