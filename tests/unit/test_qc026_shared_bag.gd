extends TestCase
## QC-026 / SG-17 (bible 0678f6a9): one shared bag. Edric starts with 1 DRAUGHT (Pass 9 §1).
## Battles read and write that bag. DEV_START_DRAUGHTS is gone. A due DRAUGHT tutorial
## with 0 in the bag is dropped.

func _session(map_id: String = "TAMAR_DEV") -> Array:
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

func test_start_bag_is_one_draught_from_data() -> void:
	eq(DataTables.int_of("res://data/stats/start.csv", "START_DRAUGHTS"), 1)
	eq(DataTables.row("res://data/stats/start.csv", "START_DRAUGHTS").status, "BIBLE")
	eq(DataTables.table("res://data/battle/battle_rules.csv").has("DEV_START_DRAUGHTS"), false)
	var pair := _session()
	var s: PlaySession = pair[1]
	eq(s.item_count("DRAUGHT"), 1)
	eq(s.items, [["DRAUGHT", 1]])
	_free(pair[0], s)

func test_battle_reads_the_bag_and_a_use_writes_back() -> void:
	var pair := _session("caravan_road")
	var s: PlaySession = pair[1]
	eq(s.item_count("DRAUGHT"), 1)
	s._battle("ROAD_TUTORIAL")
	eq(s.battle_model.draughts, 1, "bag reaches the fight")
	s.battle_model.draughts = 0   # used the kit DRAUGHT
	s._on_battle_done(BattleModel.Result.WIN)
	eq(s.item_count("DRAUGHT"), 0, "use persists on the bag")
	# a later fight sees the empty bag, not a fresh 2
	if s.battle_view != null:
		s.battle_view.free()
		s.battle_view = null
	s._battle("WARDEN_FIGHT")
	eq(s.battle_model.draughts, 0)
	_free(pair[0], s)

func test_bought_draughts_reach_the_next_fight() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	s.set_item_count("DRAUGHT", 1 + 2)  # kit + two bought at the stall
	s._battle("WARDEN_FIGHT")
	eq(s.battle_model.draughts, 3)
	_free(pair[0], s)

func test_isolated_battle_model_starts_at_zero() -> void:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	eq(BattleModel.new("ROAD_TUTORIAL", rng).draughts, 0)

func test_draught_tutorial_is_dropped_when_the_bag_is_empty() -> void:
	var flags := {}
	# turn 3, full HP: draught is due, but bag is empty → dropped, flag set, no repeat
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 2, 69, 69, false, 0)), [])
	eq(int(flags.get(BattleTutorials.FLAG_DRAUGHT, 0)), 1)
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags, 2, 10, 69, false, 0)), [])
	# with 1 in the bag the box still fires
	var f2 := {}
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", flags if false else f2, 2, 69, 69, false, 1)), ["draught"])
	# default draughts=-1 keeps the trigger-only tests' behaviour
	eq(Array(BattleTutorials.pending("ROAD_TUTORIAL", {}, 2, 69, 69)), ["draught"])
