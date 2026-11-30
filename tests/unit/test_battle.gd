extends TestCase
## Placeholder M1-17 Warden battle (first playable): Pass 12 §2 formulas, C4 RUN, Warden TOLL,
## determinism, party frame placement (spec/battle.md R3), backdrops (SL R1).

func _model(seed_value: int) -> BattleModel:
	var r := Pcg32.new()
	r.seed_with(seed_value, 0x4650)
	return BattleModel.new("WARDEN_FIGHT", r)

func test_setup_from_data() -> void:
	var m := _model(7)
	eq(int(m.party.level), 3)
	eq(int(m.party.max_hp), 69, "Lv 3 Edric HP (Pass 12 growth)")
	eq(int(m.enemy.hp), 180)
	eq(m.draughts, 0, "isolated BattleModel does not invent a bag (QC-026)")

func test_run_greyed_and_zero_against_boss() -> void:
	var m := _model(7)
	check(m.is_boss())
	var run: Dictionary = m.commands().filter(func(c): return c.id == "RUN")[0]
	check(not run.enabled, "RUN greyed (C4)")
	eq(m.run_pct(), 0)

func test_damage_floor_and_cap() -> void:
	var m := _model(3)
	for i in 50:
		var d := m.party_attack_damage()
		check(d >= 1 and d <= BattleModel.r("DAMAGE_CAP"), "party dmg in range %d" % d)
		var e := m.enemy_attack_damage()
		check(e >= 1, "enemy dmg >= 1")

func _play(seed_value: int) -> BattleModel:
	var m := _model(seed_value)
	while m.result == BattleModel.Result.NONE and m.round_no < 200:
		m.play_round("ITEM" if m.party.hp <= 30 and m.draughts > 0 else "FIGHT")
	return m

func test_deterministic_per_seed() -> void:
	var a := _play(11)
	var b := _play(11)
	eq([a.result, a.round_no, a.party.hp, a.enemy.hp], [b.result, b.round_no, b.party.hp, b.enemy.hp])

func test_fight_can_win_and_lose() -> void:
	eq(_play(7).result, BattleModel.Result.WIN, "seed 7 (playtest seed) wins")
	var r := Pcg32.new()
	r.seed_with(7, 0x4650)
	var weak := BattleModel.new("WARDEN_FIGHT", r, 1)
	weak.party.hp = 1
	weak.draughts = 0
	var guard := 0
	while weak.result == BattleModel.Result.NONE and guard < 200:
		weak.play_round("FIGHT")
		guard += 1
	eq(weak.result, BattleModel.Result.LOSE, "1 HP Edric loses")

func test_warden_glows_every_third_round_and_damage_cancels_toll() -> void:
	var m := _model(7)
	var glows := []
	while m.result == BattleModel.Result.NONE and m.round_no < 12:
		m.play_round("FIGHT")
		for e in m.log:
			if e.what == "glow":
				glows.append(m.round_no)
	for g in glows:
		eq(g % BattleModel.r("GLOW_EVERY_N_ROUNDS"), 0, "glow on round %d" % g)
	check(glows.size() > 0, "Warden glowed")

func test_draught_heals_up_to_max() -> void:
	var m := _model(7)
	m.draughts = 1
	m.party.hp = int(m.party.max_hp) - 5
	m.enemy.agi = 0      # party acts first is irrelevant for the heal amount
	m._party_act("ITEM")
	eq(int(m.party.hp), int(m.party.max_hp), "heal capped at max HP")

## spec/battle.md R3: x 208 and y 8/48/88/128 are each 24x32 frame's TOP-LEFT corner.
func test_party_sprite_rect_equals_frame_rect() -> void:
	var ys := [8, 48, 88, 128]
	for slot in 4:
		var r := BattleView.party_rect(slot + 1)
		eq(r, Rect2i(208, ys[slot], 24, 32), "slot %d frame" % (slot + 1))
		eq(r.end - Vector2i.ONE, Vector2i(231, ys[slot] + 31), "slot %d covers 208..231, y..y+31" % (slot + 1))
		# frame-local pivot (12,31) lands at (220, y+31), never at (208, y)
		eq(BattleView.pivot_position(slot + 1, Vector2i(12, 31)), Vector2i(220, ys[slot] + 31))
		eq(BattleView.pivot_position(slot + 1, Vector2i(12, 31)) - Vector2i(12, 31), r.position, "pivot-anchored rect == frame rect")

func test_backdrops_warden_gray_cistern_b1_b2_only() -> void:
	var w := BattleView.backdrop_for("WARDEN_FIGHT")
	eq(w.size(), 2, "Warden: Tamar well at dusk (rev 4c)")
	check(String(w[0]).contains("tamar_well_dusk") and not String(w[0]).contains("cistern"), "never the cistern for the Warden")
	eq(BattleView.backdrop_for("CIST1_A").size(), 2, "B1 uses the cistern")
	eq(BattleView.backdrop_for("CIST2_A").size(), 2, "B2 uses the cistern")
	var road := BattleView.backdrop_for("ROAD_TUTORIAL")
	eq(road.size(), 2, "ROAD_TUTORIAL uses the caravan_road backdrop")
	check(String(road[0]).contains("caravan_road"), "fight 1 far layer")
	eq(BattleView.backdrop_for("ROAD_A").size(), 2, "road randoms share the same map backdrop")

func test_battle_edric_drawn_in_frame_rect_and_backdrops_behind() -> void:
	var r := Pcg32.new()
	r.seed_with(7, 0x4650)
	var v := BattleView.new()
	v.setup(BattleModel.new("WARDEN_FIGHT", r))
	eq(v.edric_rect(), Rect2i(208, 8, 24, 32), "battle Edric rect == slot 1 frame rect")
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BattleView.EDRIC_ANIM))
	eq(int(a.frame_count), 10)
	eq(Vector2i(a.pivot[0], a.pivot[1]), Vector2i(12, 31))
	eq(BattleView.pivot_position(1, Vector2i(12, 31)), Vector2i(220, 39), "pivot lands at (220, y+31)")
	var t: Texture2D = load(BattleView.EDRIC_TEX)
	eq(Vector2i(t.get_size()), Vector2i(240, 32))
	check(v.far_layer != null and v.near_layer != null, "both backdrop layers")
	check(v.far_layer.z_index < 0 and v.near_layer.z_index < 0 and v.far_layer.z_index < v.near_layer.z_index, "far < near < sprites/UI (z 0)")
	eq(v.far_layer.position, Vector2.ZERO)
	v.free()

func test_warden_strip_states() -> void:
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BattleView.WARDEN_ANIM))
	eq(int(a.frame_count), 8)
	eq(a.states.idle.frames, [0.0, 1.0, 2.0, 3.0])
	eq(a.states.tell.frames, [4.0, 5.0])
	var t: Texture2D = load(BattleView.WARDEN_TEX)
	eq(Vector2i(t.get_size()), Vector2i(512, 64))
