extends TestCase
## QC-025: victory geld is credited to the shared purse (bible 0678f6a9, Pass 12 L4156).
## Road formation is 2x DUNERAT at 5 G each = 10. Warden is 90. Start is 50.

func _session(map_id: String) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, map_id)
	if map_id == "caravan_road":
		s.event_flags["ch1_road_opener_done"] = 1
		s._auto_flag = ""
		if s.text != null and s.text.model != null:
			s.text.model.phase = TextBoxModel.Phase.DONE
		if s.state == &"text":
			s._set_state(&"field")
	return [world, s]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		if s.battle_view != null:
			s.battle_view.free()
			s.battle_view = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func _live_geld() -> int:
	var gs: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameSave")
	return int(gs.live["geld"]) if gs else -1

func test_road_win_credits_10_geld() -> void:
	var pair := _session("caravan_road")
	var s: PlaySession = pair[1]
	eq(s.geld, 50)
	s._battle("ROAD_TUTORIAL")
	eq(s.battle_model.formation_geld(), 10)
	s._on_battle_done(BattleModel.Result.WIN)
	eq(s.geld, 60, "50 start + 10 road")
	eq(_live_geld(), 60)
	_free(pair[0], s)

func test_warden_win_credits_90_geld() -> void:
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	eq(s.geld, 50)
	s._battle("WARDEN_FIGHT")
	eq(s.battle_model.formation_geld(), 90)
	s._on_battle_done(BattleModel.Result.WIN)
	eq(s.geld, 140, "50 start + 90 Warden")
	eq(_live_geld(), 140)
	_free(pair[0], s)

func test_a_loss_does_not_credit_geld() -> void:
	var pair := _session("caravan_road")
	var s: PlaySession = pair[1]
	s._battle("ROAD_TUTORIAL")
	s._on_battle_done(BattleModel.Result.LOSE)
	eq(s.geld, 50)
	eq(_live_geld(), 50)
	_free(pair[0], s)
