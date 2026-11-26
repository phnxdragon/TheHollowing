extends TestCase

func test_fits_28x3() -> void:
	eq(TextFit.check("a".repeat(28) + "\\n" + "b".repeat(28) + "\\n" + "c".repeat(28)).size(), 0)

func test_29_chars_fails() -> void:
	eq(TextFit.check("a".repeat(29)).size(), 1)

func test_4_lines_fails() -> void:
	eq(TextFit.check("a\nb\nc\nd").size(), 1)

func test_hero_counts_5() -> void:
	eq(TextFit.display_len("{HERO}"), 5)
	eq(TextFit.check("{HERO}" + "a".repeat(23)).size(), 0)
	eq(TextFit.check("{HERO}" + "a".repeat(24)).size(), 1)

func test_box_split() -> void:
	eq(TextFit.check("a\nb\nc{BOX}d\ne\nf").size(), 0)

func test_speaker_max_12() -> void:
	eq(TextFit.check("hi", "a".repeat(13)).size(), 1)

func _box(text: String, extra: Dictionary = {}) -> Dictionary:
	var r := {"key": "K", "scene": "ch1_x", "beat": "b", "speaker": "SYSTEM", "portrait": "0", "border": "white", "input": "any", "mode": "normal", "speed": "default", "text": text}
	r.merge(extra, true)
	return r

func test_confirm_token_counts_3() -> void:
	eq(TextFit.display_len("Press {CONFIRM} to read on."), 21)
	eq(TextFit.check_box(_box("{CONFIRM}" + "a".repeat(25))).size(), 0)
	eq(TextFit.check_box(_box("{CONFIRM}" + "a".repeat(26))).size(), 1)

func test_combo_line_and_speaker_caps() -> void:
	eq(TextFit.COMBO_LINE_MAX, 16)
	eq(TextFit.SPEAKER_MAX, 12)
	eq(TextFit.check_combo_line("Shatterheat").size(), 0)
	eq(TextFit.check_combo_line("SEVENTEEN CHARS!!").size(), 1, "17 > 16")
	eq(TextFit.check_combo_line("ABCDEFGHIJKLMNOP").size(), 0, "16 fits")
	eq(TextFit.check_speaker("TWELVE CHARS").size(), 0)
	eq(TextFit.check_speaker("THIRTEEN CHRS").size(), 1)
	eq(TextFit.check_speaker("{HERO}").size(), 0)
	eq(TextFit.check_box({"speaker": "THIRTEEN CHRS", "text": "Hi."}).size() > 0, true, "box applies speaker cap")
	for r in CsvTable.load_file("res://data/magic/combos.csv").rows:
		eq(TextFit.check_combo_line(String(r["battle_line"])).size(), 0, String(r["id"]))

func test_check_name() -> void:
	eq(TextFit.check_name("SEACAVES").size(), 0)
	eq(TextFit.check_name("CITY BELL").size(), 1, "9 chars")
	eq(TextFit.check_name("A\u2014B").size(), 0, "em dash is a font glyph")
	eq(TextFit.check_name("CAF\u00c9").size(), 1, "accented letter rejected")
	eq(TextFit.check_name("").size(), 1)

func test_charset() -> void:
	eq(TextFit.FONT_CHARSET.length(), 93, "CC-04: 92 ASCII + em dash")
	eq(TextFit.check_box(_box("Fifty\u2014gone")).size(), 0, "em dash is in the font")
	eq(TextFit.check_box(_box("Fifty \u2013 gone")).size(), 1, "en dash is not")
	eq(TextFit.check_box(_box("\u2026")).size(), 1, "ellipsis char is not (use ...)")
	eq(TextFit.check_box(_box("Caf\u00e9")).size(), 1)
	eq(TextFit.check_box(_box("Sir? Why is the well")).size(), 0)

func test_wrap_hygiene() -> void:
	eq(TextFit.check_box(_box("a\\n\\nb")).size(), 1, "empty line")
	eq(TextFit.check_box(_box(" lead")).size(), 1)
	eq(TextFit.check_box(_box("two  spaces")).size(), 1)

func test_hold_rules() -> void:
	eq(TextFit.check_box(_box("", {"mode": "hold", "speaker": ""})).size(), 0)
	eq(TextFit.check_box(_box("x", {"mode": "hold", "speaker": ""})).size(), 1)
	eq(TextFit.check_box(_box("", {"mode": "normal"})).size(), 1, "silent box must be a hold")

func test_oru_rules() -> void:
	var oru := {"speaker": "", "border": "broken", "speed": "slow"}
	eq(TextFit.check_box(_box("Carry them for us.", oru)).size(), 0)
	eq(TextFit.check_box(_box("Carry them for me.", oru)).size(), 0)
	check(TextFit.check_box(_box("I was never weak.", oru)).size() == 1, "no 'I' before Ch 9")
	eq(TextFit.check_box(_box("I was never weak.", oru.merged({"scene": "ch9_reveal"}))).size(), 0, "after the reveal: fine")
	eq(TextFit.check_box(_box("I'm here.", oru)).size(), 1)
	eq(TextFit.check_box(_box("x", oru.merged({"speed": "default"}, true))).size(), 1, "always Slow")
	eq(TextFit.check_box(_box("x", oru.merged({"speaker": "ORU"}, true))).size(), 1, "no name")
	eq(TextFit.check_box(_box("x", oru.merged({"portrait": "1"}, true))).size(), 1, "no portrait")

func test_whisper_rules() -> void:
	var w := {"speaker": "", "border": "broken", "mode": "auto"}
	eq(TextFit.check_box(_box("...who's ringing...", w)).size(), 0)
	eq(TextFit.check_box(_box("...Who's ringing...", w)).size(), 1, "lowercase")
	eq(TextFit.check_box(_box("who's ringing", w)).size(), 1, "wrapped in ...")
	eq(TextFit.check_box(_box("...a...\\n...b...", w)).size(), 1, "1 line")
	eq(TextFit.check_box(_box("...a...", w.merged({"border": "white"}, true))).size(), 1, "broken border")

func test_portrait_list() -> void:
	var p := {"{HERO}": "EDRIC", "TOBIN": "TOBIN"}
	eq(TextFit.check_box(_box("x", {"speaker": "TOBIN", "portrait": "1"}), p).size(), 0)
	eq(TextFit.check_box(_box("x", {"speaker": "PRECENTOR", "portrait": "1"}), p).size(), 1)

func test_four_boxes_per_turn_with_pairs() -> void:
	var rows := [
		_box("a", {"key": "1"}),
		_box("b", {"key": "2", "input": "touch"}), _box("b", {"key": "3", "input": "press"}),
		_box("c", {"key": "4", "input": "touch"}), _box("c", {"key": "5", "input": "press"}),
		_box("d", {"key": "6"}),
	]
	eq(TextFit.check_turns(rows).size(), 0, "pairs count once: 4 boxes")
	rows.append(_box("e", {"key": "7"}))
	eq(TextFit.check_turns(rows).size(), 1, "5th box fails")
	eq(TextFit.check_turns(rows)[0][0], "7")

func test_turn_resets_on_speaker_beat_and_choice() -> void:
	var rows := []
	for i in 4:
		rows.append(_box("x", {"key": "a%d" % i}))
	rows.append(_box("y", {"key": "t", "speaker": "TOBIN"}))
	for i in 4:
		rows.append(_box("x", {"key": "b%d" % i}))
	eq(TextFit.check_turns(rows).size(), 0)
	var c := [_box("x"), _box("x"), _box("x"), _box("YES / NO", {"mode": "choice"}), _box("x"), _box("x")]
	eq(TextFit.check_turns(c).size(), 0, "choice gives control back")
	var h := [_box("x"), _box("x"), _box("", {"mode": "hold", "speaker": ""}), _box("x"), _box("x"), _box("x")]
	eq(TextFit.check_turns(h).size(), 1, "holds don't reset the turn")

func test_wrap() -> void:
	var l := TextFit.wrap("{HERO} received a very long item name here today")
	for x in l:
		check(TextFit.display_len(x) <= 28, x)
	eq(l[0], "{HERO} received a very long")
	eq(TextFit.wrap("a".repeat(30)).size(), 2)

func test_box_layout_geometry() -> void:
	eq(BoxLayout.BOX.end.y, 216, "bottom edge y=215 inclusive")
	eq(BoxLayout.PORTRAIT_WIN.end.y, BoxLayout.BOX.position.y, "window bottom 159 touches box top 160")
	check(not BoxLayout.PORTRAIT_WIN.intersects(BoxLayout.TEXT), "portrait never overlaps text")
	check(BoxLayout.PORTRAIT_WIN.grow(-8).encloses(BoxLayout.PORTRAIT_ART), "art inside 8 px border")
	check(BoxLayout.BOX.grow(-8).encloses(BoxLayout.TEXT))
	eq(BoxLayout.TEXT.size, Vector2i(28 * 8, 40))
	eq(BoxLayout.LINE_TOPS[2] + 8, 202)
	check(BoxLayout.LINE_TOPS[2] + 8 <= BoxLayout.TEXT.end.y)
	eq(BoxLayout.PROMPT.end.y, BoxLayout.BOX.end.y, "prompt on the bottom border")
	check(not BoxLayout.PROMPT.intersects(BoxLayout.TEXT), "28-char line 3 never hits the prompt")
	var tag := BoxLayout.tag_rect(12, true)
	eq(tag.position.x, 72)
	check(tag.position.x >= BoxLayout.PORTRAIT_WIN.end.x, "tag starts right of the portrait window")
	check(tag.end.x <= BoxLayout.BOX.end.x - 8, "12-char tag fits the top border")
	eq(BoxLayout.tag_rect(5, false).position.x, 16)
	check(Rect2i(0, 0, 256, 224).encloses(BoxLayout.BOX) and Rect2i(0, 0, 256, 224).encloses(BoxLayout.PORTRAIT_WIN))
	eq(BoxLayout.PORTRAIT_WIN_TOP.position.y, BoxLayout.BOX_TOP.end.y, "top variant: window below the box")

func test_real_ch1_tutorial_needs_pair_rule() -> void:
	var rows := CsvTable.load_file("res://data/text/strings_en.csv").rows
	var tut := rows.filter(func(r): return r["beat"] == "ch1_tutorial_1" and r["speaker"] == "SYSTEM")
	eq(tut.size(), 7, "7 SYSTEM rows, 3 tap/press pairs + 1")
	eq(TextFit.check_turns(rows).size(), 0, "locked Ch 1 script passes <= 4 per turn")
