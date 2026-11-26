extends TestCase
## QC-021 / SG-13 (bible c200bdd3): the read-on box shows once, only after YES.
## NO returns to the grid with no box. On touch, a tap anywhere advances it.

func _session(with_touch: bool = false) -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var touch: TouchLayer = null
	if with_touch:
		touch = TouchLayer.new()
		tree.root.add_child(touch)
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, touch, 7, "")
	_drain_prompt(s)
	return [world, s, touch]

func _drain_prompt(s: PlaySession) -> void:
	var guard := 0
	while s.state == &"text" and s._naming_prompt and guard < 400:
		if s.text != null and s.text.model != null:
			s.text.model.tick({"confirm": true})
			if not s.text.model.active():
				s._on_text_done(s.text.model.choices)
		guard += 1

func _advance_box(s: PlaySession) -> void:
	var guard := 0
	while s.state == &"text" and s.text != null and s.text.model != null and s.text.model.active() and guard < 400:
		s.text.model.tick({"confirm": true})
		guard += 1
	if s.text != null and s.text.model != null and not s.text.model.active():
		s._on_text_done(s.text.model.choices)

func _free(world: Node, s: PlaySession, touch: TouchLayer = null) -> void:
	if s != null and is_instance_valid(s):
		s._unbind_naming_touch()
		s.free()
	if world != null and is_instance_valid(world):
		world.free()
	if touch != null and is_instance_valid(touch):
		touch.free()

func test_readon_shows_once_after_yes_only() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	s.naming_model.jump_to_end()
	s.naming_model.confirm()
	s._on_name_entered()
	eq(s.state, &"text")
	eq(s.text.model.current().get("key", ""), "CH1_NAMING_02")
	# Confirm YES.
	var guard := 0
	while s.text.model.active() and s.text.model.phase != TextBoxModel.Phase.CHOICE and guard < 400:
		s.text.model.tick({"confirm": true})
		guard += 1
	s.text.model.tick({"confirm": true})
	if not s.text.model.active():
		s._on_text_done(s.text.model.choices)
	eq(s._naming_readon, true)
	eq(s.state, &"text")
	var key := String(s.text.model.current().get("key", ""))
	check(key == "CH1_NAMING_03" or key == "CH1_NAMING_04", "read-on box after YES")
	_advance_box(s)
	check(s.field_model != null and s.field_model.map.id == "caravan_road")
	_free(world, s)

func test_no_returns_to_the_grid_with_no_readon_box() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	s.naming_model.jump_to_end()
	s.naming_model.confirm()
	s._on_name_entered()
	var shown := []
	var guard := 0
	while s.state == &"text" and s.text != null and s.text.model != null and guard < 400:
		var ph = s.text.model.phase
		if s.text.model.active():
			shown.append(String(s.text.model.current().get("key", "")))
		if ph == TextBoxModel.Phase.CHOICE:
			s.text.model.tick({"cancel": true})
		elif ph == TextBoxModel.Phase.CRAWL or ph == TextBoxModel.Phase.WAIT:
			s.text.model.tick({"confirm": true})
		else:
			s.text.model.tick({})
		if not s.text.model.active():
			s._on_text_done(s.text.model.choices)
		guard += 1
	eq(s.state, &"naming")
	eq(s.naming_model.name, "EDRIC")
	check(s.naming_model.on_end)
	check(s.field_model == null, "NO does not start the road")
	check(not ("CH1_NAMING_03" in shown) and not ("CH1_NAMING_04" in shown), "no read-on after NO")
	_free(world, s)

func test_touch_tap_anywhere_advances_the_readon_box() -> void:
	var pair := _session(true)
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var touch: TouchLayer = pair[2]
	s.naming_model.jump_to_end()
	s.naming_model.confirm()
	s._on_name_entered()
	var guard := 0
	while s.text.model.active() and s.text.model.phase != TextBoxModel.Phase.CHOICE and guard < 400:
		s.text.model.tick({"confirm": true})
		guard += 1
	s.text.model.tick({"confirm": true})
	if not s.text.model.active():
		s._on_text_done(s.text.model.choices)
	eq(s._naming_readon, true)
	eq(touch.mode, TouchLayer.Mode.TEXT, "read-on is TEXT, not NAMING confirm")
	eq(touch.naming_confirm, false)
	var rkey := String(s.text.model.current().get("key", ""))
	check(rkey == "CH1_NAMING_03" or rkey == "CH1_NAMING_04", "read-on variant")
	# A tap anywhere injects CONFIRM and must not go through the YES row.
	# Crawl first, then the advancing tap.
	guard = 0
	while s.text.model.phase == TextBoxModel.Phase.CRAWL and guard < 400:
		s.text.model.tick({})
		guard += 1
	eq(s.text.model.phase, TextBoxModel.Phase.WAIT)
	# Direct tick as a TEXT-mode tap (CONFIRM), not a YES-row command.
	s.text.model.tick({"confirm": true})
	if not s.text.model.active():
		s._on_text_done(s.text.model.choices)
	check(s.field_model != null, "tap anywhere closed the read-on box")
	_free(world, s, touch)
