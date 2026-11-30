extends TestCase
## QC-024: the 12-char C2 spell row must not run into the HP column (bible/UI give no x;
## the defect is the zero gap only). HP_COL_X is a marked PLACEHOLDER (8 px gap).

func test_spell_row_and_hp_column_have_a_gap() -> void:
	eq(MenuFormat.spell_row("STONE", 2, 2), "STONE    2/2")
	eq(MenuFormat.spell_row("STONE", 2, 2).length(), 12)
	var row_end := BattleView.CMD_TEXT_X + 12 * BoxLayout.GLYPH
	eq(row_end, 120, "C2 row still ends at 119 inclusive / 120 exclusive")
	eq(BattleView.HP_COL_X, 128, "PLACEHOLDER: 8 px gap; bible/UI give no column x")
	eq(BattleView.HP_COL_X - row_end, BattleView.HP_COL_GAP)
	check(BattleView.HP_COL_X > row_end, "no zero gap: not 2/2EDRIC")
	var hp := "EDRIC 69/69"
	check(BattleView.HP_COL_X + hp.length() * BoxLayout.GLYPH <= BoxLayout.TEXT.end.x,
		"HP still inside the 28x3 text area")
