## M1-09 text engine: TextBoxModel + NamingModel (headless).
extends TestCase

func _run_until_wait(m: TextBoxModel, cap := 2000) -> int:
	var n := 0
	while m.phase == TextBoxModel.Phase.CRAWL and n < cap:
		m.tick({})
		n += 1
	return n

func _row(text: String, extra := {}) -> Dictionary:
	var r := {"key": "K", "speaker": "TOBIN", "portrait": "1", "border": "white", "input": "any", "mode": "normal", "speed": "default", "text": text}
	r.merge(extra, true)
	return r

func test_crawl_two_frames_per_char() -> void:
	var m := TextBoxModel.new([_row("ABCD")])
	m.start()
	eq(_run_until_wait(m), 8, "4 chars x 2 frames (Pass 7 §1)")
	eq(m.phase, TextBoxModel.Phase.WAIT)
	check(m.prompt_visible(), "prompt waits for A")
	m.tick({"confirm": true})
	eq(m.phase, TextBoxModel.Phase.DONE)

func test_newline_costs_no_time_and_splits_lines() -> void:
	var m := TextBoxModel.new([_row("AB\\nCD")])
	m.start()
	eq(_run_until_wait(m), 8)
	eq(m.lines(), PackedStringArray(["AB", "CD"]))

func test_hero_and_confirm_substitution() -> void:
	var m := TextBoxModel.new([_row("Easy money, {HERO}."), _row("Press {CONFIRM} to read on.")], "KAI", Callable(), "ENTER")
	m.start()
	eq(m.full_text(), "Easy money, KAI.")
	m.tick({"confirm": true}); m.tick({"confirm": true})
	eq(m.full_text(), "Press ENT to read on.", "{CONFIRM} capped at 3 (Pass 7 §7)")

func test_confirm_during_crawl_shows_rest() -> void:
	var m := TextBoxModel.new([_row("ABCDEFGH")])
	m.start()
	m.tick({"confirm": true})
	eq(m.phase, TextBoxModel.Phase.WAIT)
	eq(m.visible_text(), "ABCDEFGH")

func test_cancel_held_speeds_crawl() -> void:
	var m := TextBoxModel.new([_row("ABCDEFGH")])
	m.start()
	var n := 0
	while m.phase == TextBoxModel.Phase.CRAWL and n < 100:
		m.tick({"cancel_held": true})
		n += 1
	check(n < 16, "held CANCEL is faster than 16 frames (got %d)" % n)

func test_hold_box_cannot_be_skipped() -> void:
	var m := TextBoxModel.new([_row("", {"mode": "hold", "speaker": ""}), _row("After.")])
	m.start()
	eq(m.phase, TextBoxModel.Phase.HOLD)
	var frames := TextBoxModel.rule("HOLD_BOX_FRAMES")
	for i in frames - 1:
		m.tick({"confirm": true, "cancel_held": true})
	eq(m.phase, TextBoxModel.Phase.HOLD, "A and held B never skip a hold box")
	m.tick({})
	eq(m.full_text(), "After.")

func test_whisper_auto_dismisses_after_90_frames() -> void:
	var m := TextBoxModel.new([_row("...who's ringing...", {"mode": "auto", "border": "broken", "speaker": "", "portrait": "0"})])
	m.whisper_timer_start = &"on_show"   # pre-A-04 mode stays switchable
	m.start()
	eq(m.phase, TextBoxModel.Phase.AUTO)
	check(m.chrome().one_line and m.chrome().border == "broken" and not m.chrome().portrait and m.chrome().tag == "")
	for i in 89:
		m.tick({})
	check(m.active(), "still up at frame 89")
	m.tick({})
	eq(m.phase, TextBoxModel.Phase.DONE, "gone at 90 (Pass 7 §4), no A needed")

func test_whisper_timer_start_is_switchable() -> void:
	var w := _row("...sand in my mouth...", {"mode": "auto", "border": "broken", "speaker": "", "portrait": "0"})
	var m := TextBoxModel.new([w])
	eq(m.whisper_timer_start, &"after_typed", "A-04 Pass 7 §4 default: 90 frames after the line finishes typing")
	m.start()
	var typed: int = String(w.text).length() * TextBoxModel.rule("FRAMES_PER_CHAR_DEFAULT")
	for i in typed + 89:
		m.tick({"confirm": true})
	check(m.active(), "after_typed: still up 89 frames after typing ends")
	m.tick({})
	m.tick({})
	eq(m.phase, TextBoxModel.Phase.DONE)

func test_oru_box_slow_broken_no_tag_no_portrait() -> void:
	var rows := TextBoxModel.scene_rows(["ch1_shrine_scene_a"])
	var m := TextBoxModel.new(rows, "EDRIC")
	m.start()
	eq(m.current().key, "CH1_SCENE_A_SHRINE_01")
	var ch := m.chrome()
	eq([ch.border, ch.portrait, ch.tag], ["broken", false, ""])
	eq(m.frames_per_char(), TextBoxModel.rule("FRAMES_PER_CHAR_SLOW"), "Oru is always Slow")
	m.text_speed = &"fast"
	eq(m.frames_per_char(), TextBoxModel.rule("FRAMES_PER_CHAR_SLOW"), "whatever the player's setting")

func test_tutorial_pair_follows_last_used_input() -> void:
	var kind := [&"touch"]
	var m := TextBoxModel.new(TextBoxModel.scene_rows(["ch1_naming"]), "EDRIC", func() -> StringName: return kind[0], "Z")
	m.start()
	m.tick({"confirm": true}); m.tick({"confirm": true})   # box 1: finish crawl, advance
	m.tick({"confirm": true})                              # box 2: finish crawl
	eq(m.phase, TextBoxModel.Phase.CHOICE)
	kind[0] = &"press"           # player switches device before the pair is reached
	m.tick({"confirm": true})    # YES
	eq(m.current().key, "CH1_NAMING_04", "press row chosen at the moment the pair is reached")
	eq(m.full_text(), "Press Z to read on.")
	eq(m.choices, {"CH1_NAMING_02": "YES"})
	check(not ("CH1_NAMING_03" in m.shown_keys), "touch twin never shown")

func test_choice_tap_needs_second_tap() -> void:
	var m := TextBoxModel.new([_row("Save?\\nYES / NO", {"mode": "choice"})])
	m.start()
	m.tick({"confirm": true})
	eq(m.phase, TextBoxModel.Phase.CHOICE)
	m.tick({"select": 1})
	eq([m.phase, m.choice_cursor], [TextBoxModel.Phase.CHOICE, 1], "first tap only highlights")
	m.tick({"select": 1})
	eq(m.choices, {"K": "NO"})

func test_modal_consumes_input() -> void:
	var m := TextBoxModel.new([_row("Hi.")])
	m.start()
	check(m.tick({"confirm": true}), "box up: modal, input is consumed")
	check(not m.tick({"confirm": true}), "released after the last box")

func test_every_ch1_box_renders_inside_28x3() -> void:
	var rows := TextBoxModel.scene_rows(["ch1_naming", "ch1_road", "ch1_road_scene_a", "ch1_grain_wagon", "ch1_tutorial", "ch1_shrine_scene_a"])
	for kind in [&"touch", &"press"]:
		var m := TextBoxModel.new(rows, "WWWWW", func() -> StringName: return kind, "ENT")
		m.start()
		var guard := 0
		while m.active() and guard < 20000:
			var ls := m.full_text().split("\n")
			check(ls.size() <= 3, m.current().key)
			for l in ls:
				check(l.length() <= 28, "%s '%s'" % [m.current().key, l])
			m.tick({"confirm": true})
			guard += 1
		eq(m.phase, TextBoxModel.Phase.DONE)

func test_naming_cap_default_and_charset() -> void:
	var n := NamingModel.new()
	eq(n.name, "EDRIC", "default (Pass 7 §7)")
	eq(NamingModel.max_len(), 5, "Pass 11 §4 {HERO} = 5")
	eq(n.cells.size(), 93 + 2, "all 93 glyphs + BACK/END")
	for i in 5:
		n.cancel()
	eq(n.name, "")
	n.tap(n.cells.find(NamingModel.CMD_END)); n.tap(n.cells.find(NamingModel.CMD_END))
	check(not n.done, "empty name can't be confirmed")
	var a := n.cells.find("A")
	n.cursor = a
	for i in 7:
		n.confirm()
	eq(n.name, "AAAAA", "capped at 5")
	n.cursor = n.cells.find("\u2014")
	check(n.cursor >= 0, "em dash is on the grid")
	n.cancel(); n.confirm()
	eq(n.name, "AAAA\u2014")
	n.jump_to_end(); n.confirm()
	check(n.done and n.valid())

func test_naming_tap_highlights_then_types() -> void:
	var n := NamingModel.new()
	n.name = ""
	var k := n.cells.find("K")
	n.tap(k)
	eq(n.name, "", "first tap highlights")
	n.tap(k)
	eq(n.name, "K")
	eq(NamingView.cell_at(NamingView.cell_rect(k).get_center(), n.cells.size()), k, "hit test")
	var e := n.cells.find(NamingModel.CMD_END)
	eq(NamingView.cell_at(NamingView.cell_rect(e).get_center(), n.cells.size()), e)

func test_confirm_glyph() -> void:
	var b := InputBindings.new()
	b.map = InputBindings.defaults()
	eq(b.confirm_glyph(&"gamepad"), "A")
	eq(b.confirm_glyph(&"keyboard"), "ENT", "Enter is the first CONFIRM key (ruling)")
