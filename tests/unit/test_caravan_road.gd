extends TestCase

func _run_soft_loss(s: PlaySession, through: StringName = &"done") -> void:
	# Tick the SG-10 30/15/30 fade until the named phase starts, or until it finishes.
	var guard := 0
	s._tick_soft_loss_fade()
	while guard < 200:
		if through == &"done" and s._soft_loss_phase == &"":
			return
		if s._soft_loss_phase == through:
			return
		s._tick_soft_loss_fade()
		guard += 1
## M1-32 caravan road (bible L1136–L1150 / L4391): map load, 4-of-8 palette cap,
## trigger column, flag-gated east exit, scripted walk to fight 1.

func _walk(m: FieldModel, dir: String) -> Array:
	var ev := m.tick({dir: true})
	var all := ev.duplicate()
	while m.moving:
		all.append_array(m.tick({}))
	return all

func _npc(map: FieldMap, id: String) -> Dictionary:
	for n in map.npcs:
		if String(n.id) == id:
			return n
	return {}

func test_caravan_road_loads_48x14_noon_layout_and_start() -> void:
	var map := FieldMap.load_map("caravan_road")
	eq(map.size, Vector2i(48, 14))
	eq(map.ground.size(), 14)
	eq(map.objects.size(), 14)
	eq(map.start_cell, Vector2i(3, 8))
	eq(String(map.start_facing), "right")
	check(not map.blocked(map.start_cell), "start is walkable")
	# West end and the north/south dune edges are solid; east road is open.
	check(map.blocked(Vector2i(0, 8)), "west end is dune")
	check(map.blocked(Vector2i(3, 0)) and map.blocked(Vector2i(3, 13)), "north/south edges are dune")
	check(not map.blocked(Vector2i(47, 8)), "east exit lane is walkable")
	# Six 2x2 wagons (tops on row 4, bottoms on row 5), grain wagon at x 38.
	check(FileAccess.file_exists("res://assets/art/tiles/caravan/caravan_road.png"))
	check(FileAccess.file_exists("res://assets/art/tiles/caravan/caravan_road_objects.png"))
	for x in [6, 12, 18, 24, 30, 38]:
		check(map.blocked(Vector2i(x, 5)) and map.blocked(Vector2i(x + 1, 5)), "wagon at x %d" % x)
		eq(String(map.objects[4][x]), "wagon_tl")
		eq(String(map.objects[4][x + 1]), "wagon_tr")
		eq(String(map.objects[5][x]), "wagon_bl")
		eq(String(map.objects[5][x + 1]), "wagon_br")
	eq(String(map.objects[5][37]), "rock_a")

func test_caravan_road_uses_four_of_eight_sprite_palettes() -> void:
	var map := FieldMap.load_map("caravan_road")
	var pals := FieldMap.sprite_palettes(map.npcs)
	eq(pals.size(), 4, ",".join(pals))
	eq(FieldMap.palette_cap_error("caravan_road", map.npcs), "")
	for want in ["edric", "tobin", "tally_hand", "pilgrim"]:
		check(want in pals, want)
	for banned in ["tally_guard", "townsman_stall_keeper", "townsman_old_man", "townswoman", "child_girl", "child_child", "precentor", "townsman_camel_trader"]:
		check(not (banned in pals), "no " + banned)
	# Over-cap still fails the shared check.
	var day: Array = map.npcs.duplicate()
	day.append({"sprite": "precentor", "palette": "precentor"})
	day.append({"sprite": "child", "palette": "child_girl"})
	day.append({"sprite": "child", "palette": "child_child"})
	day.append({"sprite": "townswoman", "palette": "townswoman"})
	day.append({"sprite": "townsman", "palette": "townsman_old_man"})
	check(FieldMap.palette_cap_error("caravan_road", day).begins_with("caravan_road: 9 sprite palettes > 8"), "9 fails")

func test_caravan_road_npc_placements_and_sheets() -> void:
	var map := FieldMap.load_map("caravan_road")
	check(FileAccess.file_exists("res://assets/art/sprites/field/pilgrim.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/pilgrim.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tobin.png"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tally.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tally_hand.hex"))
	var axle := _npc(map, "AXLE_HAND")
	eq(axle.cell, Vector2i(7, 7))
	eq(String(axle.sprite), "tally")
	eq(String(axle.palette), "tally_hand")
	eq(String(axle.beat), "")
	var hollin := _npc(map, "HOLLIN_HAND")
	eq(hollin.cell, Vector2i(25, 7))
	eq(String(hollin.sprite), "tally")
	eq(String(hollin.palette), "tally_hand")
	eq(String(hollin.beat), "ch1_hollin_1")
	var tobin := _npc(map, "TOBIN")
	eq(tobin.cell, Vector2i(39, 7))
	eq(String(tobin.facing), "left")
	eq(String(tobin.sprite), "tobin")
	eq(String(tobin.beat), "ch1_tobin_after_1")
	var hum := _npc(map, "PILGRIM_HUMMER")
	eq(hum.cell, Vector2i(5, 9))
	eq(String(hum.sprite), "pilgrim")
	eq(String(hum.palette), "pilgrim")
	eq(_npc(map, "PILGRIM_A").cell, Vector2i(4, 6))
	eq(_npc(map, "PILGRIM_C").cell, Vector2i(8, 9))
	# Pilgrims stand on this map (no walk in data). String ids stay CH1_TAMAR_07/08
	# and CH1_ROAD_03; map binding only (SG-06, bible fe5027a1).
	for id in ["PILGRIM_A", "PILGRIM_HUMMER", "PILGRIM_C"]:
		eq(String(_npc(map, id).beat), "")
	eq(_npc(map, "PILGRIM_A").keys, ["CH1_TAMAR_07"])
	eq(_npc(map, "PILGRIM_C").keys, ["CH1_TAMAR_08"])
	eq(_npc(map, "PILGRIM_HUMMER").keys, ["CH1_ROAD_03"])
	for id in ["PILGRIM_A", "PILGRIM_HUMMER", "PILGRIM_C"]:
		eq(String(_npc(map, id).need_flag), "ch1_road_opener_done")

func test_opener_auto_scene_and_fight1_trigger_block_the_exit() -> void:
	var map := FieldMap.load_map("caravan_road")
	eq(String(map.auto_scene.get("beat", "")), "ch1_road_2")
	eq(String(map.auto_scene.get("flag", "")), "ch1_road_opener_done")
	# Full-width column at x 37, y 6–9.
	for y in range(6, 10):
		var t: Dictionary = map.trigger_at(Vector2i(37, y), {})
		check(not t.is_empty(), "trigger at 37,%d" % y)
		eq(String(t.id), "FIGHT_1")
		eq(String(t.formation), "ROAD_TUTORIAL")
		eq(t.beats, ["ch1_road_scene_a_1", "ch1_grain_wagon_1"])
		eq(String(t.set_flag), "ch1_fight1_done")
	# Spent after the fight: no trigger, east exit opens.
	var spent := {"ch1_fight1_done": 1}
	check(map.trigger_at(Vector2i(37, 8), spent).is_empty(), "trigger spent after fight 1")
	var ex: Dictionary = map.exit_at(Vector2i(47, 8), spent)
	eq(String(ex.to), "TAMAR_DEV")
	check(map.exit_at(Vector2i(47, 8), {}).is_empty(), "exit shut until the flag")
	# Can't reach the exit without crossing the trigger: dunes close y 0–4 and 10–13,
	# and a rock_a at [37,5] closes the wagon-shoulder bypass (1-tile fix).
	check(map.blocked(Vector2i(37, 5)), "rock at 37,5 closes the shoulder bypass")
	for y in range(14):
		if y >= 6 and y <= 9:
			check(not map.blocked(Vector2i(37, y)), "road at trigger y %d" % y)
		elif y != 5:
			check(map.blocked(Vector2i(37, y)), "no way around at y %d" % y)

func test_scripted_walk_hits_fight1_then_flag_opens_the_east_exit() -> void:
	var m := FieldModel.new(FieldMap.load_map("caravan_road"))
	eq(m.cell, Vector2i(3, 8))
	var hit := {}
	while m.cell.x < 37:
		var ev := _walk(m, "right")
		for e in ev:
			if e.type == "trigger":
				hit = e.trigger
	eq(m.cell, Vector2i(37, 8))
	eq(String(hit.id), "FIGHT_1")
	eq(String(hit.formation), "ROAD_TUTORIAL")
	# Before the flag the model cannot emit the Tamar exit (player is also still on the trigger).
	check(m.map.exit_at(Vector2i(47, 8), m.flags).is_empty())
	# After a win the flag spends the trigger and the road east is open.
	m.flags["ch1_fight1_done"] = 1
	check(m.map.trigger_at(m.cell, m.flags).is_empty())
	var exit_ev := {}
	while m.cell.x < 47:
		var ev2 := _walk(m, "right")
		for e2 in ev2:
			if e2.type == "exit":
				exit_ev = e2.exit
	eq(m.cell, Vector2i(47, 8))
	eq(String(exit_ev.to), "TAMAR_DEV")

func test_fight1_is_two_dunerats_run_disabled() -> void:
	var row: Dictionary = DataTables.row("res://data/stats/formations.csv", "ROAD_TUTORIAL")
	eq(String(row.members), "DUNERAT DUNERAT")
	eq(int(row.scripted), 1)
	eq(int(row.run_allowed), 0)
	var b := BattleModel.new("ROAD_TUTORIAL", Pcg32.new())
	check(b != null)
	eq(String(b.formation), "ROAD_TUTORIAL")

func test_non_humming_pilgrims_face_east() -> void:
	var map := FieldMap.load_map("caravan_road")
	eq(String(_npc(map, "PILGRIM_A").facing), "right")
	eq(String(_npc(map, "PILGRIM_C").facing), "right")
	eq(String(_npc(map, "PILGRIM_HUMMER").facing), "up")

func test_tamar_arrival_is_west_gate_facing_east() -> void:
	var map := FieldMap.load_map("caravan_road")
	var ex: Dictionary = map.exit_at(Vector2i(47, 8), {"ch1_fight1_done": 1})
	eq(String(ex.to), "TAMAR_DEV")
	eq(ex.arrival, Vector2i(2, 6), "west gate on the main E-W street, not [7,12]")
	eq(String(ex.facing), "right")
	var tamar := FieldMap.load_map("TAMAR_DEV")
	eq(tamar.start_cell, Vector2i(7, 12), "TAMAR_DEV default start stays the south street for playtests")
	check(not tamar.blocked(Vector2i(2, 6)), "west-gate cell is walkable")
	eq(String(tamar.ground[6][2]), "path_a")

func test_road_tutorial_slots_are_on_the_grid() -> void:
	eq(BattleView.enemy_rect("ROAD_TUTORIAL", 1), Rect2i(32, 80, 32, 32))
	eq(BattleView.enemy_rect("ROAD_TUTORIAL", 2), Rect2i(96, 80, 32, 32))
	for slot in [1, 2]:
		var r := BattleView.enemy_rect("ROAD_TUTORIAL", slot)
		check(r.position.y >= 48, "y >= 48")
		check(r.end.x <= 160, "left of x 160")
		check(r.position.x % 16 == 0 and r.position.y % 16 == 0, "16 px grid")
		check(r.end.y <= 160, "bottom <= y 160")
		check(not r.intersects(BattleView.message_box_rect()), "clear of message box")
	eq(BattleView.layout_errors(), PackedStringArray())

func test_re_crossing_after_a_loss_skips_scene_a() -> void:
	var map := FieldMap.load_map("caravan_road")
	var t: Dictionary = map.trigger_at(Vector2i(37, 8), {})
	eq(t.beats, ["ch1_road_scene_a_1", "ch1_grain_wagon_1"])
	eq(t.repeat_beats, ["ch1_grain_wagon_1"])
	eq(String(t.seen_flag), "ch1_scene_a_done")
	# After Scene A has played, the trigger is still live (fight not won) and only the rats box remains.
	check(not map.trigger_at(Vector2i(37, 8), {"ch1_scene_a_done": 1}).is_empty())
	check(map.trigger_at(Vector2i(37, 8), {"ch1_fight1_done": 1}).is_empty())

func test_fight1_soft_loss_resumes_m01_and_refills() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.start(world, null, 7, "caravan_road")
	s.event_flags["ch1_road_opener_done"] = 1
	s._auto_flag = ""
	s.field_model.cell = Vector2i(36, 8)
	s.field_model.facing = &"right"
	var ga := tree.root.get_node("GameAudio")
	var saved := 400000
	ga.hard_cut("M01", ga.cue.states()[0] if ga.cue else "Fresh", [], saved)
	s.party_hp = 1
	for i in s.mp_charges.size():
		s.mp_charges[i] = 0
	s._battle("ROAD_TUTORIAL")
	saved = s.pre_fight_sample
	check(saved >= 400000, "pre-fight sample is the playing position, not a bar-3 restart")
	check(saved != 260875)
	eq(s.battle_model.formation, "ROAD_TUTORIAL")
	s.battle_model.result = BattleModel.Result.LOSE
	s.last_result = BattleModel.Result.LOSE
	s._end_fade_started = false
	s._jingle_pending = false
	_run_soft_loss(s, &"fade_in")
	eq(s.field_model.cell, Vector2i(36, 8))
	eq(String(s.field_model.facing), "right")
	eq(s.party_hp, s.party_max_hp, "full HP after soft loss")
	eq(s.party_max_hp > 0, true)
	for i in s.mp_charges.size():
		eq(s.mp_charges[i], PartyStats.charges(BattleModel.r("WARDEN_PARTY_LEVEL"), i + 1), "charges refilled SL%d" % (i + 1))
	eq(s.resumed_sample, saved, "resume position == pre-fight position")
	eq(ga.cue.id if ga.cue else "", "M01")
	eq(ga.last_entry_sample, saved)
	eq(s.jingle_played, "")
	eq(s.jingle_cue, "")
	eq(int(s.event_flags.get("ch1_fight1_done", 0)), 0, "win flag stays off")
	eq(s.state, &"field")
	if s.battle_view != null:
		s.battle_view.free()
		s.battle_view = null
	s.free()
	world.free()

func test_retry_after_soft_loss_is_not_an_auto_loss() -> void:
	# QC-013: after one soft loss, the next ROAD_TUTORIAL must stay playable.
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "caravan_road")
	s.event_flags["ch1_road_opener_done"] = 1
	s._auto_flag = ""
	s.field_model.cell = Vector2i(36, 8)
	s.field_model.facing = &"right"
	s._battle("ROAD_TUTORIAL")
	s.battle_model.result = BattleModel.Result.LOSE
	s._end_fade_started = false
	_run_soft_loss(s, &"done")
	eq(s.state, &"field")
	eq(s.last_result, BattleModel.Result.NONE, "loss flag cleared during the black hold")
	eq(s.party_hp, s.party_max_hp)
	s._battle("ROAD_TUTORIAL")
	eq(s.last_result, BattleModel.Result.NONE, "retry clears the stale loss")
	eq(s.battle_model.result, BattleModel.Result.NONE)
	check(not s._is_fight1_soft_loss(), "retry is not a soft loss at start")
	eq(s.state, &"battle")
	eq(int(s.battle_model.party.hp), s.party_max_hp, "full HP at retry start")
	if s.battle_view != null:
		s.battle_view.free()
		s.battle_view = null
	s.free()
	world.free()

func test_road_tutorial_fights_both_dunerats() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	eq(m.enemies.size(), 2)
	eq(String(m.enemies[0].id), "DUNERAT")
	eq(String(m.enemies[1].id), "DUNERAT")
	eq(int(m.enemies[0].hp), 12)
	eq(int(m.enemies[1].hp), 12)
	eq(m.enemies[0], m.enemy, "enemy stays aliases to slot 0")
	eq(m.formation_xp(), 10)
	eq(m.formation_geld(), 10)
	var boxes := BattleText.victory_boxes_for(m)
	eq(str(boxes), str([PackedStringArray(["VICTORY"]), PackedStringArray(["10 XP", "10 GELD"])]))
	# One FIGHT on slot 0 can KO at most one rat (12 HP, ~20+ dmg) and must not win the fight.
	m.play_round("FIGHT", 0)
	check(int(m.enemies[0].hp) < 12 or m.log.size() > 0, "an action happened")
	eq(m.result, BattleModel.Result.NONE, "killing one rat does not win")
	# Target the second explicitly; finish both.
	var guard := 0
	while m.result == BattleModel.Result.NONE and guard < 40:
		var t := 1 if int(m.enemies[0].hp) <= 0 else 0
		m.play_round("FIGHT", t)
		guard += 1
	eq(m.result, BattleModel.Result.WIN)
	eq(int(m.enemies[0].hp), 0)
	eq(int(m.enemies[1].hp), 0)
	check(m.all_down())

func test_road_tutorial_first_ko_flag_and_warden_has_one_enemy() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var road := BattleModel.new("ROAD_TUTORIAL", rng)
	road.play_round("FIGHT", 0)
	# Force a clean first KO of slot 0 only, leaving slot 1 up.
	if int(road.enemies[0].hp) > 0:
		var was := int(road.enemies[0].hp)
		road.enemies[0].hp = 0
		road._note_ko(road.enemies[0], was)
	check(road.tutorial_first_ko or road._ko_count >= 1, "first KO is recorded")
	check(not road.all_down())
	var w := Pcg32.new()
	w.seed_with(7, 0x4650)
	var boss := BattleModel.new("WARDEN_FIGHT", w)
	eq(boss.enemies.size(), 1)
	eq(int(boss.enemy.hp), 180)
	eq(boss.formation_xp(), 135)
	eq(boss.formation_geld(), 90)
	eq(str(BattleText.victory_boxes_for(boss)), str(BattleText.victory_boxes(boss.enemy)))

func test_fight_taps_are_full_frames_and_skip_ko() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	eq(BattleView.enemy_rect("ROAD_TUTORIAL", 1), Rect2i(32, 80, 32, 32), "slot 1: full frame, no padding")
	eq(BattleView.enemy_rect("ROAD_TUTORIAL", 2), Rect2i(96, 80, 32, 32), "slot 2: full frame, no padding")
	eq(bv.enemy_index_at(Vector2i(32, 80)), 0)
	eq(bv.enemy_index_at(Vector2i(63, 111)), 0)
	eq(bv.enemy_index_at(Vector2i(30, 78)), 0, "QC-008: tap frame is the slot plus 2 px")
	eq(bv.enemy_index_at(Vector2i(65, 111)), 0, "QC-008: slot 1 tap frame right edge")
	eq(bv.enemy_index_at(Vector2i(29, 80)), -1, "outside the tap frame")
	eq(bv.enemy_index_at(Vector2i(66, 80)), -1, "gap between the two tap frames")
	eq(bv.enemy_index_at(Vector2i(96, 80)), 1)
	eq(bv.enemy_index_at(Vector2i(94, 80)), 1, "QC-008: slot 2 tap frame left pad")
	eq(bv.enemy_index_at(Vector2i(93, 80)), -1)
	eq(bv.apply_enemy_tap(0), &"ignore", "command phase: ignored")
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_index, 0, "DUNERAT A pre-highlighted")
	eq(bv.apply_enemy_tap(1), &"highlight", "tap the other moves the highlight")
	eq(bv.target_index, 1)
	eq(m.round_no, 0, "highlight does not play the round")
	eq(bv.apply_enemy_tap(1), &"confirm", "tap the highlighted enemy confirms")
	# Keyboard / pad: up/down skip a KO (input-parity: arrows, WASD, D-pad -> up/down).
	bv._cancel_target()
	m.enemies[0].hp = 0
	bv._confirm_command(0)
	eq(bv.target_index, 1, "default highlight skips the KO")
	eq(bv.enemy_index_at(Vector2i(32, 80)), -1, "KO'd frame is untappable")
	eq(bv.apply_enemy_tap(0), &"ignore")
	bv.target_index = 1
	bv._step_target(1)
	eq(bv.target_index, 1, "cycle skips the KO and stays on the living rat")
	bv._step_target(-1)
	eq(bv.target_index, 1)
	bv.free()

func test_modal_tutorial_does_not_fire_during_targeting() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	var fired := []
	bv.need_tutorial.connect(func(b): fired.append(b))
	# This test is about the KO box, so the turn-1/2 command boxes are already marked done.
	for f in [BattleTutorials.FLAG_FIGHT, BattleTutorials.FLAG_RUN, BattleTutorials.FLAG_STONE, BattleTutorials.FLAG_DRAUGHT]:
		bv.tutorial_flags[f] = 1
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	m.tutorial_first_ko = true
	bv._maybe_tutorial()
	eq(fired, [], "SYSTEM box does not open mid-target")
	eq(m.tutorial_first_ko, true, "flag is kept until a between-steps moment")
	bv._cancel_target()
	eq(bv.phase, BattleView.PHASE_COMMAND)
	bv._maybe_tutorial()
	eq(fired, ["ko"], "fires between steps, on the command step")
	eq(m.tutorial_first_ko, false)
	bv.free()

func test_modal_dismiss_tap_does_not_confirm_a_target() -> void:
	# R4 / M1-07: the tap that closes a modal SYSTEM box is consumed and must not
	# fall through to confirm a highlighted enemy.
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET)
	eq(bv.target_index, 0)
	var rounds := m.round_no
	bv.set_modal_lock(true)
	var pos := BattleView.enemy_rect("ROAD_TUTORIAL", 1).position + Vector2i(8, 8)
	bv._on_image_tap(pos)
	# Unlock as the box closes; a dismiss tap lands on the highlighted rat and CONFIRM is down.
	bv.set_modal_lock(false)
	bv._on_image_tap(pos)
	Input.action_press("confirm")
	bv._physics_process(0.0)
	eq(m.round_no, rounds, "dismiss frame did not start a round")
	eq(m.log, [], "dismiss frame did not confirm a target")
	eq(bv.phase, BattleView.PHASE_TARGET)
	Input.action_release("confirm")
	# After the latch, a real confirm still works.
	bv._physics_process(0.0)
	bv._confirm_target()
	check(m.round_no > rounds or not m.log.is_empty(), "a later confirm still plays")
	bv.free()


func test_command_tutorial_triggers_per_10_38_ruling() -> void:
	var flags := {}
	# Turn 1 (round_no 0): FIGHT then RUN.
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 0, 69, 69)), ["fight", "run"])
	eq(Array(BattleTutorials.pending("WARDEN_FIGHT", flags, 0, 69, 69)), [], "only fight 1")
	flags[BattleTutorials.FLAG_FIGHT] = 1
	flags[BattleTutorials.FLAG_RUN] = 1
	# Turn 2: STONE. HP still full: no DRAUGHT yet.
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 1, 69, 69)), ["stone"])
	# DRAUGHT at the first under-50% prompt (34*2 == 68 < 69).
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 1, 34, 69)), ["stone", "draught"])
	flags[BattleTutorials.FLAG_STONE] = 1
	# Turn 3 forces DRAUGHT if it has not shown.
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 2, 69, 69)), ["draught"])
	flags[BattleTutorials.FLAG_DRAUGHT] = 1
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 2, 10, 69)), [])
	# KO joins the command-prompt queue, never mid-target.
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 1, 69, 69, true)), ["ko"])


func test_unshown_tutorials_are_dropped_and_do_not_repeat() -> void:
	var flags := {}
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 0, 69, 69)), ["fight", "run"])
	BattleTutorials.drop_unshown(flags)
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 0, 69, 69)), [])
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 1, 10, 69, true)), [], "dropped boxes do not repeat after a soft loss")


func test_command_tutorials_do_not_fire_mid_target_or_mid_spell() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	var fired := []
	bv.need_tutorial.connect(func(b): fired.append(b))
	bv._confirm_command(0)    # FIGHT -> target
	eq(bv.phase, BattleView.PHASE_TARGET)
	bv._maybe_tutorial()
	eq(fired, [])
	bv._cancel_target()
	# SPELL submenu is also not a command prompt.
	# SPELL is command index 1.
	bv._confirm_command(1)
	eq(bv.phase, BattleView.PHASE_SPELL)
	bv._maybe_tutorial()
	eq(fired, [])
	# Back on the command column, turn 1 boxes fire.
	bv.phase = BattleView.PHASE_COMMAND
	bv._maybe_tutorial()
	eq(fired, ["fight,run"])
	bv.free()


func test_dismiss_of_command_tutorial_does_not_confirm_fight() -> void:
	# Same latch as the KO-box fall-through test, covering 02/03 on the first prompt.
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	var bv := BattleView.new()
	bv.setup(m)
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	bv.set_modal_lock(true)
	bv._select = 0
	bv.set_modal_lock(false)
	var gi := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameInput")
	if gi:
		Input.action_press("confirm")
	bv._physics_process(0.0)
	if gi:
		Input.action_release("confirm")
	eq(m.round_no, 0, "dismiss frame does not start a round")
	eq(m.log, [])
	bv.phase = BattleView.PHASE_COMMAND
	bv.cursor = 0
	bv._confirm_command(0)
	eq(bv.phase, BattleView.PHASE_TARGET, "FIGHT still works after the latch")
	bv.free()

func test_road_pilgrims_talk_after_the_opener() -> void:
	var map := FieldMap.load_map("caravan_road")
	var m := FieldModel.new(map)
	m.flags = {}
	var a := _npc(map, "PILGRIM_A")
	m.cell = a.cell + Vector2i(-1, 0)
	m.facing = &"right"
	eq(m.tick({"confirm": true}), [], "silent before the opener")
	m.flags["ch1_road_opener_done"] = 1
	var ev := m.tick({"confirm": true})
	eq(ev.size(), 1)
	eq(String(ev[0].type), "talk")
	eq(ev[0].npc.keys, ["CH1_TAMAR_07"])
	var c := _npc(map, "PILGRIM_C")
	m.cell = c.cell + Vector2i(-1, 0)
	ev = m.tick({"confirm": true})
	eq(ev.size(), 1)
	eq(ev[0].npc.keys, ["CH1_TAMAR_08"])
	var h := _npc(map, "PILGRIM_HUMMER")
	m.cell = h.cell + Vector2i(0, 1)
	m.facing = &"up"
	ev = m.tick({"confirm": true})
	eq(ev.size(), 1)
	eq(ev[0].npc.keys, ["CH1_ROAD_03"], "hummer repeats the hum")
	# 4 of 8 palettes unchanged
	eq(FieldMap.sprite_palettes(map.npcs).size(), 4)

func test_tamar_day_has_no_pilgrim_lines() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	for n in map.npcs:
		check(String(n.sprite) != "pilgrim", String(n.id))
		var keys: Array = n.get("keys", [])
		check(not ("CH1_TAMAR_07" in keys or "CH1_TAMAR_08" in keys), String(n.id))
