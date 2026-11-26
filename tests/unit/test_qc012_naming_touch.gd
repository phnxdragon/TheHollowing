extends TestCase
## QC-012: naming must not use TouchLayer TEXT mode. Taps go to NamingModel.tap(cell_at)
## with no CONFIRM or CANCEL injected. Only BACK (or key/pad CANCEL) deletes a letter.
## END fires from its own cell, or MENU then CONFIRM.

func _gi() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("GameInput")

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "")
	_drain_naming_prompt(s)
	return [world, s]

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
		s._unbind_naming_touch()
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func test_naming_uses_naming_mode_not_text() -> void:
	var touch := TouchLayer.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(touch)
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, touch, 7, "")
	_drain_naming_prompt(s)
	eq(s.state, &"naming")
	eq(touch.mode, TouchLayer.Mode.NAMING, "naming is not TEXT mode")
	s._unbind_naming_touch()
	s.free()
	world.free()
	touch.free()

func test_naming_mode_does_not_inject_confirm_or_cancel() -> void:
	var gi := _gi()
	# Clear any leftover actions from earlier tests.
	Input.action_release(&"confirm")
	Input.action_release(&"cancel")
	var touch := TouchLayer.new()
	Engine.get_main_loop().root.add_child(touch)
	touch.set_mode(TouchLayer.Mode.NAMING)
	touch._press(0, Vector2(80, 80))
	check(not Input.is_action_pressed(&"cancel"), "NAMING must not hold CANCEL")
	check(not Input.is_action_pressed(&"confirm"), "NAMING must not hold CONFIRM")
	touch._release(0)
	touch.free()

func test_image_taps_type_and_end_without_deleting() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var gi := _gi()
	eq(s.naming_model.name, "EDRIC")
	# A miss must not delete.
	gi.image_tap(Vector2i(1, 1))
	eq(s.naming_model.name, "EDRIC", "tap outside a cell does nothing")
	# Footer BACK is one tap (cancel once); not a grid cell.
	s.naming_model.cancel()
	eq(s.naming_model.name, "EDRI")
	while s.naming_model.name.length() > 0:
		s.naming_model.cancel()
	eq(s.naming_model.name, "")
	s.naming_model.cancel()
	eq(s.naming_model.name, "", "BACK on an empty name is silent")
	for ch in ["T", "O", "B", "I", "N"]:
		var i := s.naming_model.cells.find(ch)
		var p := NamingView.cell_rect(i).get_center()
		if s.naming_model.on_end or s.naming_model.cursor != i:
			gi.image_tap(p)
		gi.image_tap(p)
	eq(s.naming_model.name, "TOBIN")
	# END is a side-column target, not a grid cell.
	s.naming_model.tap(NamingModel.CMD_END)
	s.naming_model.tap(NamingModel.CMD_END)
	check(s.naming_model.done, "END fires the name")
	if s.naming_model.done:
		s._on_name_entered()
	eq(s.state, &"text", "END opens the confirm box")
	_free(world, s)

func test_only_back_or_cancel_deletes_a_letter() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var gi := _gi()
	eq(s.naming_model.name, "EDRIC")
	# Letter cell: highlight then fire appends nothing (already at max), never deletes.
	var a := s.naming_model.cells.find("A")
	var p := NamingView.cell_rect(a).get_center()
	gi.image_tap(p)
	gi.image_tap(p)
	eq(s.naming_model.name, "EDRIC", "a 6th letter does nothing")
	# Key/pad CANCEL still deletes.
	s.naming_model.cancel()
	eq(s.naming_model.name, "EDRI")
	_free(world, s)

func test_naming_33x33_grid_rects() -> void:
	# naming.md drop-in; identical on every device, including R1.
	eq(NamingView.COLS, 6)
	eq(NamingView.ORIGIN, Vector2i(14, 31))
	eq(NamingView.CELL, Vector2i(33, 33))
	eq(NamingView.PITCH, Vector2i(39, 39))
	eq(NamingView.cell_rect(0), Rect2i(14, 31, 33, 33))
	eq(NamingView.cell_rect(5), Rect2i(14 + 39 * 5, 31, 33, 33))
	eq(NamingView.cell_rect(6), Rect2i(14, 31 + 39, 33, 33))
	eq(NamingView.cell_rect(29), Rect2i(14 + 39 * 5, 31 + 39 * 4, 33, 33))
	# Gaps take no taps.
	eq(NamingView.cell_at(Vector2i(14 + 33 + 1, 31 + 16), 29), -1, "gap between col 0 and 1")
	eq(NamingView.cell_at(Vector2i(14 + 16, 31 + 33 + 1), 29), -1, "gap between row 0 and 1")
	# Empty slots on page 1 (26 letters): slot 26+ is dead.
	eq(NamingView.cell_at(NamingView.cell_rect(0).get_center(), 26), 0)
	eq(NamingView.cell_at(NamingView.cell_rect(25).get_center(), 26), 25)
	eq(NamingView.cell_at(NamingView.cell_rect(26).get_center(), 26), -1)
	eq(NamingView.cell_at(NamingView.cell_rect(26).get_center(), 29), 26, "page 2 has 29")
	eq(NamingView.cell_at(Vector2i(0, 0), 29), -1)
	# Phones: strip is art only.
	eq(NamingView.strip_at(NamingView.STRIP_END.get_center(), true), "")
	eq(NamingView.strip_at(NamingView.TAB_ABC.get_center(), true), "")
	eq(NamingView.strip_at(NamingView.STRIP_END.get_center(), false), NamingModel.CMD_END)
	eq(NamingView.strip_at(NamingView.TAB_ABC.get_center(), false), NamingModel.LABEL_ABC)
	eq(NamingView.strip_at(NamingView.TAB_ABC_LOWER.get_center(), false), NamingModel.LABEL_ABC_LOWER)

func test_naming_column_cmds_and_confirm_no_returns_to_end() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	eq(s.naming_model.name, "EDRIC")
	check(s.naming_model.on_end)
	# Footer BACK, one tap.
	s._on_naming_cmd(&"back")
	eq(s.naming_model.name, "EDRI")
	s._on_naming_cmd(&"page2")
	eq(s.naming_model.page, 2)
	s._on_naming_cmd(&"page2")
	eq(s.naming_model.page, 2, "current tab is silent")
	s._on_naming_cmd(&"page1")
	eq(s.naming_model.page, 1)
	# Put the default back and fire END (already highlighted: one tap).
	s.naming_model.name = "EDRIC"
	s.naming_model.jump_to_end()
	s.naming_model.done = false
	s._on_naming_cmd(&"end")
	check(s.naming_model.done)
	eq(s.state, &"text")
	var guard := 0
	while s.state == &"text" and s.text != null and s.text.model != null and guard < 400:
		var phase = s.text.model.phase
		if phase == TextBoxModel.Phase.CHOICE:
			s.text.model.tick({"cancel": true})
		elif phase == TextBoxModel.Phase.CRAWL or phase == TextBoxModel.Phase.WAIT:
			s.text.model.tick({"confirm": true})
		else:
			s.text.model.tick({})
		if not s.text.model.active():
			s._on_text_done(s.text.model.choices)
		guard += 1
	eq(s.state, &"naming", "NO returns to the grid")
	eq(s.naming_model.name, "EDRIC", "name is kept")
	check(s.naming_model.on_end, "cursor is back on END")
	check(not s.naming_model.done)
	_free(world, s)

func test_end_tap_through_the_touch_layer_opens_confirm() -> void:
	# Naming touch merge gate: END must be two-tapped through TouchLayer, not via
	# NamingModel.tap or _on_naming_cmd directly, and the confirm box must open.
	var tree := Engine.get_main_loop() as SceneTree
	var touch := TouchLayer.new()
	tree.root.add_child(touch)
	var disp := GameDisplay.new()
	disp.layout = IntegerScaler.compute(Vector2i(256, 224), Rect2i(0, 0, 256, 224))
	touch._display = disp
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, touch, 7, "")
	_drain_naming_prompt(s)
	eq(s.state, &"naming")
	eq(touch.mode, TouchLayer.Mode.NAMING)
	check(s.naming_model.on_end, "END starts highlighted")
	var p := Vector2(NamingView.STRIP_END.get_center())
	# Q1: already highlighted, one tap fires; send a second in case.
	touch._press(0, p)
	touch._release(0)
	if not s.naming_model.done:
		touch._press(0, p)
		touch._release(0)
	check(s.naming_model.done, "END fired through the touch layer")
	eq(s.state, &"text", "confirm box opened")
	eq(s.text.model.current().get("key", ""), "CH1_NAMING_02")
	s._unbind_naming_touch()
	s.free()
	world.free()
	touch.free()
	disp.free()

