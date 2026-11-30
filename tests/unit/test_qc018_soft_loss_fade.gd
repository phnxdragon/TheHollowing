extends TestCase
## QC-018 / SG-10 (L4420): the losing round plays in full (messages + KO_01),
## then a 30-frame fade to black, 15 frames of black with the state reset, and
## a 30-frame fade-in. Music fades over the same 30 frames; field music starts
## at the fade-in.

func _session() -> Array:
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
	# start() may have opened the road opener; drop it so tests own the text layer.
	s._auto_flag = ""
	if s.text != null and s.text.model != null:
		s.text.model.phase = TextBoxModel.Phase.DONE
	if s.state == &"text":
		s._set_state(&"field")
	return [world, s, tree.root.get_node("GameAudio")]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		if s.battle_view != null:
			s.battle_view.free()
			s.battle_view = null
		if s._screen_fade != null and is_instance_valid(s._screen_fade):
			s._screen_fade.free()
			s._screen_fade = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func test_soft_loss_frame_counts_are_bible_values() -> void:
	eq(BattleModel.r("SOFT_LOSS_FADE_OUT_FRAMES"), 30)
	eq(BattleModel.r("SOFT_LOSS_BLACK_FRAMES"), 15)
	eq(BattleModel.r("SOFT_LOSS_FADE_IN_FRAMES"), 30)

func test_losing_round_finishes_before_the_fade_starts() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	s._battle("ROAD_TUTORIAL")
	s.battle_model.result = BattleModel.Result.LOSE
	check(s._is_fight1_soft_loss())
	eq(s._soft_loss_ready, false)
	s._physics_process(0.0)
	eq(s._soft_loss_phase, &"", "fade waits for the action log")
	eq(s.state, &"battle")
	s._on_battle_done(BattleModel.Result.LOSE)
	eq(s._soft_loss_ready, true)
	s._physics_process(0.0)
	eq(s._soft_loss_phase, &"fade_out")
	_free(world, s)

func test_soft_loss_is_30_15_30_and_resets_during_black() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var ga: Node = pair[2]
	var saved := 400000
	ga.hard_cut("M01", ga.cue.states()[0] if ga.cue else "Fresh", [], saved)
	s._battle("ROAD_TUTORIAL")
	saved = s.pre_fight_sample
	s.party_hp = 1
	s.battle_model.result = BattleModel.Result.LOSE
	s.last_result = BattleModel.Result.LOSE
	s._tick_soft_loss_fade()
	eq(s._soft_loss_phase, &"fade_out")
	eq(is_equal_approx(ga.fading_out_seconds, 0.5), true, "music fades over the same 30 frames")
	check(s._screen_fade != null)
	eq(s.state, &"battle", "field does not return during fade-out")
	var out_n := BattleModel.r("SOFT_LOSS_FADE_OUT_FRAMES")
	# First tick already consumed one fade-out frame.
	for i in out_n - 1:
		s._tick_soft_loss_fade()
	eq(s._soft_loss_phase, &"black")
	eq(s.state, &"field")
	eq(s.field_model.cell, Vector2i(36, 8))
	eq(String(s.field_model.facing), "right")
	eq(s.party_hp, s.party_max_hp)
	eq(s.last_result, BattleModel.Result.NONE, "loss flag cleared during black")
	eq(int(s.event_flags.get("ch1_fight1_done", 0)), 0, "trigger stays armed")
	check(s.resumed_sample != saved, "field music has not started yet")
	var black_n := BattleModel.r("SOFT_LOSS_BLACK_FRAMES")
	for i in black_n:
		s._tick_soft_loss_fade()
	eq(s._soft_loss_phase, &"fade_in")
	eq(s.resumed_sample, saved, "field music starts at the fade-in")
	eq(ga.cue.id if ga.cue else "", "M01")
	eq(ga.last_entry_sample, saved)
	var in_n := BattleModel.r("SOFT_LOSS_FADE_IN_FRAMES")
	for i in in_n:
		s._tick_soft_loss_fade()
	eq(s._soft_loss_phase, &"")
	eq(s._soft_loss_done, true)
	eq(s.state, &"field")
	check(s._screen_fade == null or not is_instance_valid(s._screen_fade), "fade overlay is gone")
	_free(world, s)

func test_pending_ko_01_plays_after_the_log_and_before_the_fade() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	s._battle("ROAD_TUTORIAL")
	s.battle_model.result = BattleModel.Result.LOSE
	s.battle_model.tutorial_first_ko = true
	s._on_battle_done(BattleModel.Result.LOSE)
	eq(s._soft_loss_ready, false)
	eq(s.state, &"text")
	eq(s.text.model.current().get("key", ""), "CH1_TUTORIAL_KO_01")
	eq(s._soft_loss_phase, &"")
	var guard := 0
	while s.state == &"text" and s._soft_loss_ko and guard < 400:
		if s.text != null and s.text.model != null:
			s.text.model.tick({"confirm": true})
			if not s.text.model.active():
				s._on_text_done(s.text.model.choices)
		guard += 1
	eq(s._soft_loss_ready, true)
	eq(int(s.event_flags.get(BattleTutorials.FLAG_KO, 0)), 1)
	eq(s.state, &"battle")
	s._physics_process(0.0)
	eq(s._soft_loss_phase, &"fade_out")
	_free(world, s)
