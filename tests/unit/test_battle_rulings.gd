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
