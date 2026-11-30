extends TestCase
## QC-016 / L4420: after_battle return music applies only on the map the battle
## started on. Entering Tamar always plays M16 (location_music), never M10.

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

func test_road_win_returns_m10_but_tamar_plays_m16() -> void:
	var pair := _session("caravan_road")
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var ga: Node = pair[2]
	s._battle("ROAD_TUTORIAL")
	eq(s._battle_map_id, "caravan_road")
	s.last_result = BattleModel.Result.WIN
	s.event_flags["ch1_fight1_done"] = 1
	if s.battle_view != null:
		s.battle_view.queue_free()
		s.battle_view = null
	if s.field_view != null:
		s.field_view.visible = true
	s._enter_field()
	eq(ga.cue.id if ga.cue else "", "M10", "return music on the battle's start map")
	s._load_field("TAMAR_DEV")
	s._enter_field()
	eq(s.field_model.map.id, "TAMAR_DEV")
	eq(ga.cue.id if ga.cue else "", "M16", "entering Tamar always plays M16")
	eq(s.last_result, BattleModel.Result.WIN, "stale WIN does not override Tamar")
	_free(world, s)
