extends TestCase
## QC-023: after a road win the GameSave party copy must hold the live battle HP, not the
## pre-battle HP, at the moment XP is synced (bible §5 L3849 suspend / L3873 party stats).

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "caravan_road")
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

func test_road_win_at_64_saves_64_with_the_xp() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	eq(s.party_hp, 69)
	s._battle("ROAD_TUTORIAL")
	s.battle_model.party.hp = 64          # the QC repro: Edric ends the road fight at 64/69
	var xp0 := s.party_xp
	s._on_battle_done(BattleModel.Result.WIN)
	var gs: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameSave")
	check(gs != null)
	var body: Dictionary = gs.live["party"][0]
	eq(int(body.xp), xp0 + s.battle_model.formation_xp(), "XP synced")
	eq(int(body.hp), 64, "same sync carries the live HP (was 69)")
	eq(s.party_hp, 64)
	_free(world, s)
