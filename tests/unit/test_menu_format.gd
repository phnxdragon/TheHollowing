extends TestCase
## Pass 11 §6 C2/C3/C4 rulings (decisions log 2026-11-26).

func test_spell_row_exact() -> void:
	eq(MenuFormat.spell_row("STONE", 3, 4), "STONE    3/4")
	eq(MenuFormat.spell_row("SHOULDER", 9, 9), "SHOULDER 9/9", "8-char name, no pad")
	eq(MenuFormat.spell_row("BRACE", 0, 2), "BRACE    0/2")

func test_item_row_exact() -> void:
	eq(MenuFormat.item_row("DRAUGHT", 9), "DRAUGHT : 9")
	eq(MenuFormat.item_row("DRAUGHT", 99), "DRAUGHT :99")
	eq(MenuFormat.item_row("BALM", 12), "BALM    :12")
	eq(MenuFormat.item_row("BITTERS", 1).length(), 11)

func test_rows_fit_glyph_set() -> void:
	for s in [MenuFormat.spell_row("STONE", 3, 4), MenuFormat.item_row("DRAUGHT", 9)]:
		for ch in s:
			check(ch in TextFit.FONT_CHARSET, "glyph %s" % ch)

func test_item_stack_cap_99() -> void:
	eq(MenuFormat.stack_cap(), 99)
	eq(MenuFormat.add_to_stack(98, 5), 99)
	eq(MenuFormat.item_row("DRAUGHT", 150), "DRAUGHT :99")

func test_field_only_items_greyed_not_hidden() -> void:
	var e := MenuFormat.battle_item_entries([["DRAUGHT", 2], ["BEDROLL", 1]])
	eq(e.size(), 2, "BEDROLL is listed (not hidden)")
	eq(e[0].enabled, true)
	eq(e[1].enabled, false, "C3: greyed")
	eq(e[1].text, "BEDROLL : 1")

func test_first_live_row() -> void:
	# SG-39 (bible 12f9ee20 L4497): cursor opens on the first live row from the top.
	eq(MenuFormat.first_live_row([true, false, true]), 0)
	eq(MenuFormat.first_live_row([false, true, true]), 1)
	eq(MenuFormat.first_live_row([false, false, true]), 2)
	eq(MenuFormat.first_live_row([false, false, false]), 0)
	eq(MenuFormat.first_live_row([]), 0)
	eq(MenuFormat.first_live_row([{"enabled": false}, {"enabled": true}]), 1)

