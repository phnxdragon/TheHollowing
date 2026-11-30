extends TestCase
## QC-019 / SG-11 (L4420): tutorials due at one prompt queue in order FIGHT, RUN,
## STONE, DRAUGHT; command input enables after the last; the device variant is
## locked when each box opens.

func _pair_rows(keys: Array) -> Array:
	var want := {}
	for k in keys:
		want[String(k)] = true
	var rows := []
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		if want.has(String(r["key"])):
			rows.append(r)
	return rows

func _advance(m: TextBoxModel) -> void:
	var guard := 0
	while m.active() and m.phase != TextBoxModel.Phase.WAIT and guard < 200:
		m.tick({"confirm": true})
		guard += 1
	if m.phase == TextBoxModel.Phase.WAIT:
		m.tick({"confirm": true})

func test_device_variant_locks_when_the_box_opens() -> void:
	var kind := [&"touch"]
	var m := TextBoxModel.new(_pair_rows(["CH1_TUTORIAL_02", "CH1_TUTORIAL_03"]), "EDRIC",
		func() -> StringName: return kind[0], "ENT")
	m.start()
	eq(m.current().get("key", ""), "CH1_TUTORIAL_02")
	kind[0] = &"press"
	_advance(m)
	check(not m.active() or m.phase == TextBoxModel.Phase.DONE, "run ends after the locked variant")
	eq(m.shown_keys, ["CH1_TUTORIAL_02"], "press twin is not shown after a mid-box switch")
	check(not ("CH1_TUTORIAL_03" in m.shown_keys))

func test_switch_before_the_pair_is_still_honoured() -> void:
	# Existing naming behaviour: lock when the touch/press pair is reached, not at run start.
	var kind := [&"touch"]
	var m := TextBoxModel.new(TextBoxModel.scene_rows(["ch1_naming"]), "EDRIC",
		func() -> StringName: return kind[0], "Z")
	m.start()
	m.tick({"confirm": true}); m.tick({"confirm": true})
	m.tick({"confirm": true})
	eq(m.phase, TextBoxModel.Phase.CHOICE)
	kind[0] = &"press"
	m.tick({"confirm": true})
	eq(m.current().key, "CH1_NAMING_04")
	check(not ("CH1_NAMING_03" in m.shown_keys))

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
	s._battle("ROAD_TUTORIAL")
	return [world, s]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		if s.battle_view != null:
			s.battle_view.free()
			s.battle_view = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func _drain_box(s: PlaySession) -> String:
	var key := ""
	if s.text != null and s.text.model != null and s.text.model.active():
		key = String(s.text.model.current().get("key", ""))
	var guard := 0
	while s.text != null and s.text.model != null and s.text.model.active() and guard < 400:
		s.text.model.tick({"confirm": true})
		guard += 1
	if s.text != null and s.text.model != null and not s.text.model.active():
		s._on_text_done(s.text.model.choices)
	return key

func test_queued_tutorials_play_in_sg11_order_then_unlock() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	s._on_battle_tutorial("fight,run,stone,draught")
	eq(s._tutorial_kind, "fight")
	eq(s.battle_view.commands_locked, true)
	var seen: Array = []
	seen.append(_drain_box(s))
	eq(s._tutorial_kind, "run")
	eq(s.battle_view.commands_locked, true, "input stays locked between boxes")
	seen.append(_drain_box(s))
	eq(s._tutorial_kind, "stone")
	seen.append(_drain_box(s))
	eq(s._tutorial_kind, "draught")
	seen.append(_drain_box(s))
	eq(s._battle_tutorial, false)
	eq(s.battle_view.commands_locked, false, "input enables only after the last box")
	eq(s.state, &"battle")
	eq(seen, ["CH1_TUTORIAL_03", "CH1_TUTORIAL_08", "CH1_TUTORIAL_05", "CH1_TUTORIAL_07"],
		"press variants in FIGHT, RUN, STONE, DRAUGHT order")
	_free(world, s)
