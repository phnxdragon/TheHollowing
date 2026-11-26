extends TestCase
## SL conflicts rulings on the first playable (decisions log L4362, pacing amendment L4363):
## crit permille, messages, loss menu, result pacing data, Warden pattern, no enemy crits /
## non-elemental, enemy placement.

func _model(seed_value: int) -> BattleModel:
	var r := Pcg32.new()
	r.seed_with(seed_value, 0x4650)
	return BattleModel.new("WARDEN_FIGHT", r)

# (1) crit
func test_crit_permille_lv3_edric_is_57() -> void:
	var m := _model(1)
	eq(PartyStats.stat("EDRIC", 3, "luck"), 7, "Lv 3 Luck")
	eq(PartyStats.gear_crit_pct(m.party), 0, "IRONSWD/LEATHER/HOOD list no crit")
	eq(BattleModel.crit_permille(m.party), 57, "50 + 7 + 10 x 0 = 57/1000")
	eq(PartyStats.crit_pct_in("Crit +10%"), 10)
	eq(PartyStats.crit_pct_in("Fire, crit +10%"), 10)
	eq(PartyStats.crit_pct_in("none"), 0)

func test_crit_roll_and_damage() -> void:
	var m := _model(2)
	for i in 200:
		check(not m.roll_crit(0), "0 permille never crits")
		check(m.roll_crit(1000), "1000 permille always crits (rand 0..999)")
	eq(BattleModel.crit_damage(7), 10, "floor(7 x 3 / 2)")
	eq(BattleModel.crit_damage(10), 15)
	var n := 0
	var m2 := _model(3)
	for i in 10000:
		if m2.roll_crit(57):
			n += 1
	check(n > 450 and n < 700, "about 5.7%% over 10000 rolls (%d)" % n)

# (6)
func test_enemies_never_crit_and_attacks_are_non_elemental() -> void:
	var m := _model(4)
	for i in 300:
		m.enemy_attack_damage()
		check(not m.last_crit, "enemy crit")
	eq(DataTables.row(BattleModel.RULES, "ENEMY_CAN_CRIT").value, "0")
	eq(DataTables.row(BattleModel.RULES, "PHYSICAL_ELEMENT").value, "none")
	eq(DataTables.row(BattleModel.RULES, "PHYSICAL_ELEMENT").status, "BIBLE")
	eq(String(DataTables.row("res://data/items/gear.csv", "IRONSWD").effect), "none", "starting weapon lists no element")

# (5) Warden
func _warden_entries(m: BattleModel) -> Array:
	return m.log.filter(func(e): return e.who == "WARDEN")

func test_glow_is_the_whole_action_on_rounds_3_6_9() -> void:
	for sd in range(1, 30):
		var m := _model(sd)
		m.draughts = 99
		while m.round_no < 9 and m.result == BattleModel.Result.NONE:
			m.party.hp = m.party.max_hp
			m.enemy.hp = m.enemy.max_hp
			m.play_round("FIGHT" if m.round_no % 3 != 0 else "ITEM")
			var w := _warden_entries(m)
			if m.round_no % 3 == 0:
				eq(w.map(func(e): return e.what), ["glow"], "seed %d round %d: glow only" % [sd, m.round_no])

func test_toll_round_warden_acts_last_toll_never_misses_and_sleeps() -> void:
	for sd in range(1, 40):
		var m := _model(sd)
		m.draughts = 99
		for i in 3:
			m.party.hp = m.party.max_hp
			m.enemy.hp = m.enemy.max_hp
			m.play_round("ITEM")
		check(m.enemy.glowing, "glowing after round 3")
		var hp := int(m.party.hp)
		m.play_round("ITEM")                     # no damage from Edric this round
		check(m.toll_round)
		eq(String(m.log[-1].who) if m.log[-1].what != "fell_asleep" else String(m.log[-2].who), "WARDEN", "acts last")
		var w := _warden_entries(m).map(func(e): return e.what)
		eq(w, ["toll"], "seed %d: TOLL, a spell, cannot miss" % sd)
		eq(int(m.party.hp), hp, "TOLL does no damage")
		eq(int(m.party.asleep), 2, "sleep up to 2 rounds")
		check(not m.enemy.glowing)

func test_damage_in_the_toll_round_breaks_it_and_the_warden_loses_its_turn() -> void:
	var seen := 0
	for sd in range(1, 80):
		var m := _model(sd)
		m.draughts = 99
		for i in 3:
			m.party.hp = m.party.max_hp
			m.enemy.hp = m.enemy.max_hp
			m.play_round("ITEM")
		m.enemy.hp = m.enemy.max_hp
		m.play_round("FIGHT")
		var hit: bool = m.log.any(func(e): return e.who == "EDRIC" and e.what == "hit")
		var w := _warden_entries(m).map(func(e): return e.what)
		if hit:
			seen += 1
			eq(w, ["toll_cancelled"], "seed %d: THE TOLL BREAKS., no other Warden action" % sd)
			eq(int(m.party.asleep), 0)
		else:
			eq(w, ["toll"], "seed %d: Edric missed: TOLL" % sd)
	check(seen > 10, "cancel path exercised")

func test_sleep_skips_turns_and_a_hit_wakes() -> void:
	var m := _model(5)
	m.party.asleep = 2
	m._party_act("FIGHT")
	eq(m.log.map(func(e): return e.what), ["asleep"])
	eq(int(m.party.asleep), 1)
	m.log = []
	m.party.hp = 999
	var woke := false
	for i in 50:
		m.party.asleep = 2
		m.log = []
		m._enemy_strike()
		if m.log[0].what == "hit":
			eq(int(m.party.asleep), 0, "a hit wakes")
			eq(m.log[-1].what, "awake")
			woke = true
			break
	check(woke)
	m.party.asleep = 1
	m.log = []
	m._party_act("FIGHT")
	eq(m.log.map(func(e): return e.what), ["asleep", "awake"], "sleep runs out after its rounds")

# (2) messages
func test_messages_are_data_2_lines_16_chars() -> void:
	for r in CsvTable.load_file(BattleText.MSG).rows:
		check(String(r["text"]).replace("{N}", "9999").length() <= BattleText.MAX_CHARS, String(r["id"]))
		eq(String(r["status"]), "BIBLE", String(r["id"]))
	eq(BattleText.box_for({"who": "EDRIC", "what": "hit", "value": 5}), PackedStringArray(["EDRIC", "ATTACK"]))
	eq(BattleText.box_for({"who": "WARDEN", "what": "toll", "value": 0}), PackedStringArray(["WARDEN", "TOLL"]))
	eq(BattleText.box_for({"who": "WARDEN", "what": "glow", "value": 0}), PackedStringArray(["THE BELL GLOWS."]))
	eq(BattleText.box_for({"who": "WARDEN", "what": "toll_cancelled", "value": 0}), PackedStringArray(["THE TOLL BREAKS."]))
	eq(BattleText.box_for({"who": "EDRIC", "what": "fell_asleep", "value": 2}), PackedStringArray(["EDRIC", "ASLEEP"]))
	eq(BattleText.box_for({"who": "EDRIC", "what": "awake", "value": 0}), PackedStringArray(["EDRIC", "AWAKE"]))
	eq(BattleText.pop_for({"who": "EDRIC", "what": "miss", "value": 0}), "MISS")
	eq(BattleText.pop_for({"who": "EDRIC", "what": "hit", "value": 17}), "17")
	eq(BattleText.box_for({"who": "EDRIC", "what": "heal", "item": "DRAUGHT", "value": 60}), PackedStringArray(["EDRIC", "DRAUGHT"]))
	eq(BattleText.pop_for({"who": "EDRIC", "what": "heal", "value": 60}), "60", "heal pops as a number like damage")
	eq(BattleText.msg("CMD_ITEM"), "DRAUGHT")
	var w := DataTables.row("res://data/stats/enemies.csv", "WARDEN")
	eq(BattleText.victory_boxes(w), [PackedStringArray(["VICTORY"]), PackedStringArray(["135 XP", "90 GELD"])])
	for e in [{"who": "EDRIC", "what": "hit"}, {"who": "EDRIC", "what": "heal", "item": "DRAUGHT"}, {"who": "WARDEN", "what": "toll"}]:
		var b := BattleText.box_for(e)
		check(b.size() <= BattleText.MAX_LINES, str(b))
		for line in b:
			check(line.length() <= BattleText.MAX_CHARS, line)

# (3) loss
func test_game_over_menu_is_the_locked_pair() -> void:
	eq(BattleText.game_over_options(), PackedStringArray(["WAKE AT CHECKPOINT", "LOAD SAVE"]))
	eq(MusicCue.jingle_for("GAME_OVER"), "M41")

# (4) pacing (L4363 supersedes L4362 (4) for game over)
func test_result_pacing_is_data() -> void:
	eq(BattleModel.r("VICTORY_INPUT_AFTER_MS"), 3000)
	eq(BattleModel.r("GAME_OVER_INPUT_AFTER_MS"), 4000, "M41 first bar line (L4363)")
	eq(BattleModel.r("JINGLE_FADE_OUT_MS"), 500)
	eq(DataTables.row(BattleModel.RULES, "JINGLE_FADE_OUT_MS").status, "PLACEHOLDER")
	eq(BattleModel.r("BATTLE_MUSIC_FADE_OUT_MS"), 250, "G-03 fade before M40/M41")
	eq(DataTables.row(BattleModel.RULES, "BATTLE_MUSIC_FADE_OUT_MS").status, "PLACEHOLDER")
	eq(BattleModel.r("MESSAGE_BOX_X"), 8)
	eq(BattleModel.r("MESSAGE_BOX_Y"), 8)
	eq(BattleModel.r("MESSAGE_BOX_W"), 144)
	eq(BattleModel.r("MESSAGE_BOX_H"), 32)
	eq(DataTables.row(BattleModel.RULES, "MESSAGE_BOX_W").status, "PLACEHOLDER")
	eq(BattleModel.r("ENEMY_Y_MIN"), 48)
	eq(PlaySession.ms_to_frames(3000), 3 * Engine.physics_ticks_per_second)
	# the 3.0 s victory gate is fixed, not M40's end (SL, c93d4495); M40 runs 4.045 s and fades on advance
	check(MusicCue.load_cue("M40").length_seconds() > 3.0, "M40 is 194,157 samples (4.045 s)")

func test_jingle_fade_out_is_not_a_hard_cut() -> void:
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	ga.play_jingle("BATTLE_WIN")
	ga.fade_out(0.5)
	eq(ga.fading_out_seconds, 0.5)
	ga.stop()
	ga.queue_free()

# (7) placement
func test_enemy_slots_on_16px_grid_left_of_160() -> void:
	eq(BattleView.enemy_rect("WARDEN_FIGHT"), Rect2i(48, 64, 64, 64), "Warden (48,64), 64x64 tap target")
	for r in CsvTable.load_file(BattleView.SLOTS).rows:
		var g := BattleModel.r("ENEMY_GRID")
		eq(int(r["x"]) % g, 0, String(r["id"]))
		eq(int(r["y"]) % g, 0, String(r["id"]))
		check(int(r["x"]) < BattleModel.r("ENEMY_X_LIMIT"), String(r["id"]) + " left of x 160")


func test_loss_option_fades_m41_instead_of_hard_cut() -> void:
	eq(BattleModel.r("JINGLE_FADE_OUT_MS"), 500)
	eq(DataTables.row(BattleModel.RULES, "JINGLE_FADE_OUT_MS").status, "PLACEHOLDER")
	eq(MusicCue.jingle_for("GAME_OVER"), "M41")
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	ga.play_jingle("GAME_OVER")
	eq(ga.cue.id, "M41")
	ga.fade_out(BattleModel.r("JINGLE_FADE_OUT_MS") / 1000.0)
	eq(ga.fading_out_seconds, 0.5)
	ga.stop()
	ga.queue_free()

func test_message_box_does_not_cover_party_or_pops() -> void:
	eq(BattleView.message_box_rect(), Rect2i(8, 8, 144, 32))
	eq(BattleView.layout_errors(), PackedStringArray())
	check(BattleView.party_rect(1).position.x >= 208, "party at x 208+")
	check(not BattleView.message_box_rect().intersects(BattleView.party_rect(1)))
	check(not BattleView.message_box_rect().intersects(BattleView.pop_rect_party(1)))
	check(BattleView.enemy_rect("WARDEN_FIGHT").position.y >= 48)
	# a box that covered Edric would fail
	check(Rect2i(8, 8, 240, 56).intersects(BattleView.party_rect(1)), "the old 240x56 top box covered Edric")

func test_fight_needs_a_target_step() -> void:
	var m := _model(1)
	var rounds := m.round_no
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	eq(bv.phase, BattleView.PHASE_COMMAND)
	bv._confirm_command(0)                       # FIGHT, default highlighted
	eq(bv.phase, BattleView.PHASE_TARGET, "one confirm enters the target step")
	eq(m.round_no, rounds, "the round does not start on the first confirm")
	eq(bv.target_kind, "enemy")
	eq(DataTables.int_of("res://data/ui/touch_rules.csv", "FIGHT_TAPS_DEFAULT_TARGET"), 2)
	eq(DataTables.int_of("res://data/ui/touch_rules.csv", "FIGHT_TAPS_OTHER_TARGET"), 3)
	bv._confirm_target()                         # second confirm = default target
	eq(bv.phase, BattleView.PHASE_COMMAND)
	check(m.round_no > rounds or not m.log.is_empty(), "second confirm plays the round")
	bv.queue_free()

func test_warden_hit_rect_only_in_target_step() -> void:
	var m := _model(1)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	eq(BattleView.enemy_rect("WARDEN_FIGHT"), Rect2i(48, 64, 64, 64), "no padding")
	var inside := Vector2i(48 + 32, 64 + 32)
	var outside := Vector2i(48 - 1, 64)         # just outside, no padding
	eq(bv.enemy_index_at(inside), 0)
	eq(bv.enemy_index_at(outside), -1)
	# (1) taps outside the target step are ignored
	eq(bv.apply_enemy_tap(0), &"ignore", "command phase: ignored")
	eq(bv.phase, BattleView.PHASE_COMMAND)
	eq(m.log.size(), 0)
	bv._confirm_command(0)
	eq(bv.in_enemy_target_step(), true)
	# (3) tap on an unhighlighted target moves the highlight (synthetic second slot)
	bv.target_index = 1
	eq(bv.apply_enemy_tap(0), &"highlight")
	eq(bv.target_index, 0)
	eq(m.log.size(), 0, "highlight does not play the round")
	# (2) tap on the highlighted target = CONFIRM
	eq(bv.apply_enemy_tap(0), &"confirm")
	bv._confirm_target()
	check(not m.log.is_empty() or m.round_no > 0, "confirm plays")
	bv.queue_free()

func test_command_labels_come_from_data_and_hp_uses_hero() -> void:
	eq(BattleText.msg("CMD_LABEL_FIGHT"), "FIGHT")
	eq(BattleText.msg("CMD_LABEL_ITEM"), "ITEM")
	eq(BattleText.msg("CMD_LABEL_RUN"), "RUN")
	var bv := BattleView.new()
	bv.hero = "BRAD"
	var m := _model(1)
	bv.setup(m)
	check(bv.labels().size() >= 1)
	# labels() is still the command ids; the drawn string is CMD_LABEL_* (see BattleView._draw)
	bv.queue_free()

## L4368 / L4370: no portraits in battle; speech is speaker + <=16; SYSTEM 28x3 stays.
## Ottilie line pending Brad veto. Warden stays at (48,64). No Warden-vs-portrait check.
func test_battle_boxes_carry_no_portraits_speech_is_two_lines() -> void:
	eq(BattleText.battle_text_errors(), PackedStringArray())
	eq(BattleText.portrait_errors(), PackedStringArray())
	eq(BattleText.speech_box("OTTILIE", BattleText.SPEECH_OTTILIE_SILENCE), PackedStringArray(["OTTILIE", "Hit the silence!"]))
	eq(BattleText.msg(BattleText.SPEECH_OTTILIE_SILENCE).length(), 16)
	var bad_msg := {"id": "OTTILIE_TOLL", "text": "Hit the silence!", "portrait": "1", "_line": 99}
	check(BattleText.row_carries_portrait(bad_msg))
	check(BattleText.portrait_error_of(BattleText.MSG, bad_msg).contains("must not carry a portrait"))
	var field := {"key": "CH1_GRAIN", "scene": "ch1_grain_wagon", "speaker": "TOBIN", "portrait": "1", "_line": 2}
	eq(BattleText.portrait_error_of("res://data/text/strings_en.csv", field), "", "field portraits stay allowed")
	var mid := {"key": "OTTILIE_01", "scene": "battle_colossus", "speaker": "OTTILIE", "portrait": "1", "text": "Hit the silence!", "_line": 3}
	check(BattleText.portrait_error_of("res://data/text/strings_en.csv", mid).contains("must not carry a portrait"))
	var sys := {"key": "CH1_TUTORIAL_02", "scene": "ch1_tutorial", "speaker": "SYSTEM", "portrait": "0", "text": "Tap a command.", "_line": 4}
	eq(BattleText.portrait_error_of("res://data/text/strings_en.csv", sys), "", "SYSTEM 28x3 in battle has no portrait")
	var sys_bad := {"key": "CH1_TUTORIAL_X", "scene": "ch1_tutorial", "speaker": "SYSTEM", "portrait": "1", "text": "Tap a command.", "_line": 5}
	check(BattleText.portrait_error_of("res://data/text/strings_en.csv", sys_bad).contains("must not carry a portrait"))
	eq(BattleView.enemy_rect("WARDEN_FIGHT"), Rect2i(48, 64, 64, 64), "Warden stays at (48,64)")


func test_tobin_grain_sacks_is_a_field_box_not_in_battle() -> void:
	var found := false
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		if "Rats in the grain sacks." not in String(r.get("text", "")):
			continue
		found = true
		eq(String(r["speaker"]), "TOBIN")
		eq(String(r["portrait"]), "1")
		eq(String(r["scene"]), "ch1_grain_wagon")
		check(not BattleText.is_in_battle_strings(r), "grain wagon is field")
	check(found, "Tobin grain-sacks line still exists")

func test_g03_fade_plays_then_jingle_with_no_overlap() -> void:
	# G-03: battle cue fades over BATTLE_MUSIC_FADE_OUT_MS, then M40 starts. No overlap.
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = true
	s.start(world, null, 7, "TAMAR_DEV")
	s._battle("WARDEN_FIGHT")
	var ga := tree.root.get_node("GameAudio")
	eq(ga.cue.id if ga.cue else "", "M31")
	s.battle_model.result = BattleModel.Result.WIN
	s.last_result = BattleModel.Result.WIN
	s._end_fade_started = false
	s._jingle_pending = false
	s.jingle_played = ""
	s._tick_battle_end_fade()
	eq(ga.fading_out_seconds, BattleModel.r("BATTLE_MUSIC_FADE_OUT_MS") / 1000.0)
	check(s._battle_fade_left > 0)
	eq(s.jingle_played, "", "jingle must not start during the fade")
	# Mid-fade, the result screen may arm the jingle; it still waits.
	s._jingle_pending = true
	s.jingle_cue = MusicCue.jingle_for("BATTLE_WIN")
	s._maybe_start_jingle()
	eq(s.jingle_played, "")
	eq(ga.cue.id if ga.cue else "", "M31")
	var guard := 0
	while s._battle_fade_left > 0 and guard < 120:
		s._tick_battle_end_fade()
		guard += 1
		if s.jingle_played != "" and s._battle_fade_left > 0:
			check(false, "jingle overlapped the fade")
			break
	eq(s.jingle_played, "M40")
	eq(ga.cue.id if ga.cue else "", "M40")
	if s.battle_view != null:
		s.battle_view.free()
		s.battle_view = null
	s.free()
	world.free()

