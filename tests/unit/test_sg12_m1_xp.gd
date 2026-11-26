extends TestCase
## SG-12 / bible c200bdd3 (L4423): M1 awards XP (earned, shown, stored). Starting
## total is 75. The level-up check is off: no message and no stat change, even
## past 210. Edric stays Lv 3.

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

func test_m1_starting_xp_is_75_and_level_ups_are_off() -> void:
	eq(PartyStats.starting_xp(), 75, "SG-12 / c200bdd3")
	eq(DataTables.int_of("res://data/stats/xp_curve.csv", "M1_STARTING_XP"), 75)
	eq(PartyStats.m1_level_up(), false)
	eq(PartyStats.total_for_level(3), 75)
	eq(PartyStats.total_for_level(4), 210)
	eq(PartyStats.level_for_total(75), 3)
	eq(PartyStats.level_for_total(210), 4, "the curve itself still crosses 210")

func test_xp_past_210_stays_lv_3_with_no_message() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	eq(s.party_xp, 75)
	eq(s.party_level, 3)
	eq(s.party_max_hp, 69)
	eq(s.level_up_message, "")
	# Warden awards 135; 75 + 135 = 210, the Lv 4 threshold.
	s._battle("WARDEN_FIGHT")
	eq(s.battle_model.formation_xp(), 135)
	s._on_battle_done(BattleModel.Result.WIN)
	eq(s.party_xp, 210, "XP is earned and stored")
	eq(s.party_level, 3, "level-up check is off")
	eq(s.party_max_hp, 69, "no stat change")
	eq(s.level_up_message, "", "no level-up message")
	var gs: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameSave")
	check(gs != null)
	eq(int(gs.live["party"][0].xp), 210, "stored on the save body")
	eq(int(gs.live["party"][0].level), 3)
	# Past 210 still stays Lv 3.
	s.award_xp(1)
	eq(s.party_xp, 211)
	eq(s.party_level, 3)
	eq(s.level_up_message, "")
	eq(s.party_max_hp, 69)
	_free(world, s)
