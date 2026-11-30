extends TestCase
## QC-017 / L4420: closing a box on the same map never restarts or hard-cuts
## the playing cue. M01 and M10 keep their current position.

func _session(map_id: String) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.start(world, null, 7, map_id)
	s.event_flags["ch1_road_opener_done"] = 1
	s._auto_flag = ""
	return [world, s, tree.root.get_node("GameAudio")]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		if s.battle_view != null:
			s.battle_view.free()
			s.battle_view = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func _close_box(s: PlaySession) -> void:
	# Same path as a finished talk / opener: return to the field, keep the cue.
	s._on_text_done({})

func test_closing_a_box_does_not_restart_m01() -> void:
	var pair := _session("caravan_road")
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var ga: Node = pair[2]
	eq(ga.cue.id if ga.cue else "", "M01")
	var saved := 400000
	ga.hard_cut("M01", ga.cue.states()[0] if ga.cue else "Fresh", [], saved)
	eq(ga.last_entry_sample, saved)
	_close_box(s)
	eq(s.state, &"field")
	eq(ga.cue.id if ga.cue else "", "M01", "M01 keeps playing")
	eq(ga.last_entry_sample, saved, "M01 is not restarted at bar 3")
	_free(world, s)

func test_closing_a_box_does_not_restart_m10() -> void:
	var pair := _session("caravan_road")
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var ga: Node = pair[2]
	s.event_flags["ch1_fight1_done"] = 1
	s._battle("ROAD_TUTORIAL")
	s.last_result = BattleModel.Result.WIN
	if s.battle_view != null:
		s.battle_view.queue_free()
		s.battle_view = null
	if s.field_view != null:
		s.field_view.visible = true
	s._enter_field()
	eq(ga.cue.id if ga.cue else "", "M10")
	var saved := 48000
	ga.hard_cut("M10", ga.cue.states()[0] if ga.cue else "Fresh", [], saved)
	eq(ga.last_entry_sample, saved)
	_close_box(s)
	eq(ga.cue.id if ga.cue else "", "M10", "M10 keeps playing")
	eq(ga.last_entry_sample, saved, "M10 is not restarted at bar 1")
	_free(world, s)
