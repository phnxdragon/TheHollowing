extends TestCase
## M0-09 input abstraction (Pass 11 §6, CC-01).

func test_every_action_has_keyboard_and_pad_defaults() -> void:
	var b := InputBindings.new()
	for a in InputBindings.ACTIONS:
		var kinds := {}
		for x in b.map[a]:
			kinds[InputBindings.kind_of(x)] = true
		check(kinds.has("key"), "%s keyboard" % a)
		check(kinds.has("pad"), "%s gamepad" % a)

func test_snes_layout_physical_positions() -> void:
	var b := InputBindings.new()
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_B  # right face = SNES A
	eq(b.actions_for(ev), [&"confirm"])
	ev.button_index = JOY_BUTTON_A  # bottom face = SNES B
	eq(b.actions_for(ev), [&"cancel"])
	ev.button_index = JOY_BUTTON_Y  # top face = SNES X
	eq(b.actions_for(ev), [&"menu"])
	ev.button_index = JOY_BUTTON_X  # left face = SNES Y = REPEAT (A-03)
	eq(b.actions_for(ev), [&"repeat"])
	ev.button_index = JOY_BUTTON_BACK  # Select = SPEED (A-03)
	eq(b.actions_for(ev), [&"speed"])
	ev.button_index = JOY_BUTTON_START
	eq(b.actions_for(ev), [&"pause"])

func test_axis_maps_to_directions() -> void:
	var b := InputBindings.new()
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_Y; m.axis_value = -0.9
	eq(b.actions_for(m), [&"up"])

func test_rebind_moves_key_and_roundtrips_settings() -> void:
	var b := InputBindings.new()
	b.rebind(&"confirm", "key", [{"k": KEY_X}])   # X was cancel
	var e := InputEventKey.new(); e.physical_keycode = KEY_X
	eq(b.actions_for(e), [&"confirm"], "no double bind")
	e.physical_keycode = KEY_Z
	eq(b.actions_for(e), [], "old confirm key dropped")
	# JSON roundtrip (settings file stores numbers as floats)
	var d = JSON.parse_string(JSON.stringify(b.to_dict()))
	var b2 := InputBindings.new()
	b2.from_dict(d)
	e.physical_keycode = KEY_X
	eq(b2.actions_for(e), [&"confirm"])
	var pad := InputEventJoypadButton.new(); pad.button_index = JOY_BUTTON_B
	eq(b2.actions_for(pad), [&"confirm"], "pad binding untouched")

func test_rebinding_lives_in_non_synced_settings_file() -> void:
	var p := "user://test_tmp/settings.json"
	var s := SettingsStore.new(p).load_or_default()
	var b := InputBindings.new()
	b.rebind(&"menu", "key", [{"k": KEY_M}])
	s.set_value("input_bindings", b.to_dict())
	eq(s.save(), OK)
	var s2 := SettingsStore.new(p).load_or_default()
	var b2 := InputBindings.new(); b2.from_dict(s2.get_value("input_bindings"))
	var e := InputEventKey.new(); e.physical_keycode = KEY_M
	eq(b2.actions_for(e), [&"menu"])
	check(not SettingsStore.DEFAULT_PATH.begins_with("user://saves/"), "settings outside the synced save dir")
	eq(s2.get_value("device_id"), s.get_value("device_id"), "device id stable")
	DirAccess.remove_absolute(p)

func test_thumb_column_second_tap_confirms() -> void:
	var c := ThumbColumn.new()
	c.set_items(5, 0)
	eq(c.tap_row(2), {"select": 2})
	eq(c.highlighted, 2)
	eq(c.tap_row(2), {"action": &"confirm"}, "second tap = CONFIRM")
	eq(c.tap_row(0), {"select": 0})

func test_thumb_column_paging_and_footer() -> void:
	var c := ThumbColumn.new()
	c.set_items(12, 0)
	eq(c.page_count(), 3)
	eq(c.visible_rows(), 5)
	eq(c.tap_footer(0), {"action": &"page_l"})
	eq(c.tap_footer(1), {"action": &"page_r"})
	eq(c.tap_footer(2), {"action": &"cancel"}, "Back = CANCEL")
	c.set_highlight(11)
	eq(c.page, 2)
	eq(c.visible_rows(), 2)
	eq(c.tap_row(3), {}, "empty row does nothing")
	eq(c.tap_row(0), {"select": 10})

func test_dpad_hit_test() -> void:
	var ctr := Vector2(100, 100)
	eq(TouchPad.dpad_action(Vector2(100, 40), ctr, 150), &"up")
	eq(TouchPad.dpad_action(Vector2(160, 100), ctr, 150), &"right")
	eq(TouchPad.dpad_action(Vector2(100, 100), ctr, 150), &"", "dead zone")
	eq(TouchPad.dpad_action(Vector2(300, 100), ctr, 150), &"", "outside")

func test_ui_battle_field_never_read_devices() -> void:
	var bad := RegEx.create_from_string("InputEvent(Key|Joypad|ScreenTouch|ScreenDrag|Mouse)|Input\\.is_(key|joy|mouse|physical_key)|Input\\.get_joy|KEY_[A-Z]|JOY_(BUTTON|AXIS)|MOUSE_BUTTON")
	var hits: PackedStringArray = []
	for dir in ["res://src/ui", "res://src/battle", "res://src/field"]:
		for f in _gd(dir):
			var txt := FileAccess.get_file_as_string(f)
			var m := bad.search(txt)
			if m != null:
				hits.append("%s: %s" % [f, m.get_string()])
	eq(hits.size(), 0, "device access outside src/input: %s" % [hits])

func _gd(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd(dir.path_join(d)))
	return out

## A-03: REPEAT and SPEED are abstract actions with rebindable keyboard keys.
func test_repeat_speed_keyboard_rebindable() -> void:
	var b := InputBindings.new()
	b.rebind(&"repeat", "key", [{"k": KEY_F}])
	var e := InputEventKey.new(); e.physical_keycode = KEY_F
	eq(b.actions_for(e), [&"repeat"])
	b.rebind(&"speed", "key", [{"k": KEY_G}])
	e.physical_keycode = KEY_G
	eq(b.actions_for(e), [&"speed"])
