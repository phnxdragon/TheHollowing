## QC-011 / QC-022 merge gate: capture the 256x224 world and assert the dialogue
## box is visible on naming YES/NO, the road opener, and a real fight-1 tutorial
## prompt (CH1_TUTORIAL_02/03). The tutorial leg samples the box interior and
## must change when the text layer is hidden (it must not pass on the command
## box border). xvfb + opengl3 only; --headless textures are null.
extends Node

var boot: Node
var s: PlaySession
var step := "boot"
var frame := 0
var max_frames := 1800
var _tap := ""
var seen := {}
var _img_on: Image
var _tutorial_key := ""

func _ready() -> void:
	process_physics_priority = -100
	if DisplayServer.get_name() == "headless":
		_done(false, "needs xvfb+opengl3, not --headless (dummy renderer has no viewport texture)")
		return
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend("user://test_tmp/play_text_boxes")
	boot = load("res://src/core/boot.tscn").instantiate()
	add_child(boot)

func _tap_action(a: StringName) -> void:
	Input.action_press(a)
	_tap = a

func _release_all() -> void:
	for a in [&"up", &"down", &"left", &"right", &"confirm", &"menu", &"cancel"]:
		Input.action_release(a)

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > max_frames:
		_done(false, "timeout at step %s seen=%s" % [step, str(seen)])
		return
	if _tap != "":
		Input.action_release(_tap)
		_tap = ""
		return
	s = boot.get("session")
	match step:
		"boot":
			if s != null and (s.state == &"naming" or s.state == &"text"):
				step = "prompt"
		"prompt":
			if s.state == &"text" and s.text != null and s.text.is_modal():
				if not _assert_box("naming_prompt"):
					return
				step = "prompt_advance"
			elif s.state == &"naming":
				step = "name_end"
		"prompt_advance":
			if s.state == &"text":
				_tap_action(&"confirm")
			elif s.state == &"naming":
				step = "name_end"
		"name_end":
			_tap_action(&"menu")
			step = "name_confirm"
		"name_confirm":
			if s.naming_model != null and s.naming_model.done:
				step = "yesno"
			elif s.state == &"naming":
				_tap_action(&"confirm")
			else:
				step = "yesno"
		"yesno":
			if s.state == &"text" and s.text != null and s.text.is_modal():
				if not _assert_box("naming_yesno"):
					return
				step = "yes_advance"
			elif s.state == &"field":
				_done(false, "skipped YES/NO box")
		"yes_advance":
			if s.state == &"text":
				_tap_action(&"confirm")
			if s.field_model != null and (s.state == &"text" or s.state == &"field"):
				step = "opener"
		"opener":
			if s.state == &"text" and s.text != null and s.text.is_modal() and s.field_model != null:
				if not _assert_box("opener"):
					return
				step = "to_tutorial"
			elif s.state == &"field" and int(s.event_flags.get("ch1_road_opener_done", 0)) != 0:
				_done(false, "opener already done before capture")
		"to_tutorial":
			if s.state == &"text":
				_tap_action(&"confirm")
			else:
				_release_all()
				s.event_flags["ch1_road_opener_done"] = 1
				s._battle("ROAD_TUTORIAL")
				# QC-022: a real command-prompt tutorial (02/03), not _play_keys(01).
				step = "wait_tutorial"
		"wait_tutorial":
			if s.state == &"text" and s.text != null and s.text.is_modal():
				var key := String(s.text.model.current().get("key", "")) if s.text.model else ""
				if key == "CH1_TUTORIAL_02" or key == "CH1_TUTORIAL_03":
					_tutorial_key = key
					_img_on = _capture()
					if _img_on == null:
						_done(false, "no world texture at tutorial")
						return
					s.text.view.visible = false
					step = "tutorial_hidden"
			# Keep waiting for the view to fire the prompt; timeout is global.
		"tutorial_hidden":
			var img_off := _capture()
			s.text.view.visible = true
			if img_off == null:
				_done(false, "no world texture with text hidden")
				return
			var diff := _interior_diff(_img_on, img_off)
			if diff < 16:
				_done(false, "tutorial sample unchanged with text hidden (diff=%d key=%s) — gate cannot fail" % [diff, _tutorial_key])
				return
			seen["tutorial"] = diff
			print("TEXT_BOX_VISIBLE tutorial key=%s interior_diff=%d" % [_tutorial_key, diff])
			_done(true, "tags=%s key=%s" % [str(seen), _tutorial_key])

func _capture() -> Image:
	var tex = boot.display.world.get_texture()
	return tex.get_image() if tex else null

func _interior_diff(a: Image, b: Image) -> int:
	# Sample the 28×3 text band, not the shared white border (QC-022).
	var r := BoxLayout.TEXT
	var n := 0
	for y in range(r.position.y + 2, r.position.y + r.size.y - 2, 2):
		for x in range(r.position.x + 2, r.position.x + r.size.x - 2, 2):
			if x < 0 or x >= a.get_width() or y < 0 or y >= a.get_height():
				continue
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n

func _assert_box(tag: String) -> bool:
	var img: Image = boot.display.world.get_texture().get_image()
	if img == null:
		_done(false, "no world texture at " + tag)
		return false
	var hits := 0
	var y := BoxLayout.BOX.position.y + 2
	for x in range(BoxLayout.BOX.position.x + 8, BoxLayout.BOX.position.x + BoxLayout.BOX.size.x - 8, 8):
		if x < 0 or x >= img.get_width() or y < 0 or y >= img.get_height():
			continue
		var c := img.get_pixel(x, y)
		if c.r >= 0.95 and c.g >= 0.95 and c.b >= 0.95:
			hits += 1
	if hits < 8:
		_done(false, "box not visible at %s white_hits=%d" % [tag, hits])
		return false
	seen[tag] = hits
	print("TEXT_BOX_VISIBLE %s hits=%d" % [tag, hits])
	return true

func _done(ok: bool, why: String) -> void:
	_release_all()
	var line := ("PLAYTEST TEXT_BOX_VISIBLE PASS " if ok else "PLAYTEST TEXT_BOX_VISIBLE FAIL ") + why
	if ok:
		print(line)
	else:
		printerr(line)
	get_tree().quit(0 if ok else 1)
	set_physics_process(false)
