extends TestCase
## QC-011: the text layer must sit in front of naming, field and battle views.
## Pixel visibility is asserted by tests/play/text_boxes_visible.tscn (xvfb + opengl3),
## because --headless unit tests use the dummy renderer and cannot read a viewport texture.

func _world() -> SubViewport:
	var tree := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.name = "World"
	vp.size = Vector2i(256, 224)
	tree.root.add_child(vp)
	return vp

func _session(world: Node, map_id: String = "") -> PlaySession:
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, map_id)
	if map_id == "":
		_drain_naming_prompt(s)
	return s

func _drain_naming_prompt(s: PlaySession) -> void:
	var guard := 0
	while s.state == &"text" and s._naming_prompt and guard < 400:
		if s.text != null and s.text.model != null:
			s.text.model.tick({"confirm": true})
			if not s.text.model.active():
				s._on_text_done(s.text.model.choices)
		guard += 1

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		if s.battle_view != null:
			s.battle_view.free()
			s.battle_view = null
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func test_text_node_stays_in_front_of_naming_field_and_battle() -> void:
	var world := _world()
	var s := _session(world, "")
	eq(s.text.get_index(), world.get_child_count() - 1, "text is the last world child on naming")
	eq(s.text.view.z_index, 1, "text view z_index")
	check(s.naming_view != null and s.naming_view.get_index() < s.text.get_index(), "naming under text")
	s.naming_model.jump_to_end()
	s.naming_model.confirm()
	s._on_name_entered()
	eq(s.state, &"text")
	eq(s.text.get_index(), world.get_child_count() - 1, "text still last while YES/NO is up")
	var guard := 0
	while s.state == &"text" and guard < 600:
		if s.text.model != null:
			s.text.model.tick({"confirm": true})
			if not s.text.model.active():
				s._on_text_done(s.text.model.choices)
		guard += 1
	eq(s.field_model.map.id, "caravan_road")
	eq(s.text.get_index(), world.get_child_count() - 1, "text last after field load")
	check(s.field_view.get_index() < s.text.get_index(), "field under text")
	s._battle("ROAD_TUTORIAL")
	eq(s.text.get_index(), world.get_child_count() - 1, "text last after battle start")
	check(s.battle_view.get_index() < s.text.get_index(), "battle under text")
	s._play_keys(["CH1_TUTORIAL_01"])
	eq(s.text.get_index(), world.get_child_count() - 1, "text last while a tutorial box is up")
	_free(world, s)
