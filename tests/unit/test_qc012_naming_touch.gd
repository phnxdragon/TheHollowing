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
	return [world, s]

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
	# Clear via BACK cell (twice: highlight, then fire).
	var back := s.naming_model.cells.find(NamingModel.CMD_BACK)
	var bp := NamingView.cell_rect(back).get_center()
	gi.image_tap(bp)
	gi.image_tap(bp)
	eq(s.naming_model.name, "EDRI")
	# Keep deleting with BACK until empty, then type TOBIN.
	while s.naming_model.name.length() > 0:
		gi.image_tap(bp)
	eq(s.naming_model.name, "")
	for ch in ["T", "O", "B", "I", "N"]:
		var i := s.naming_model.cells.find(ch)
		var p := NamingView.cell_rect(i).get_center()
		if s.naming_model.cursor != i:
			gi.image_tap(p)
		gi.image_tap(p)
	eq(s.naming_model.name, "TOBIN")
	var end := s.naming_model.cells.find(NamingModel.CMD_END)
	var ep := NamingView.cell_rect(end).get_center()
	if s.naming_model.cursor != end:
		gi.image_tap(ep)
	gi.image_tap(ep)
	check(s.naming_model.done, "END cell fires the name")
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
