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

## SL ruling (Pass 11 §6, log 2026-11-26): pads follow the platform convention.
## Godot JOY_BUTTON_A/B/X/Y are positions: bottom/right/left/top.
func test_pad_conventional_layout() -> void:
	var b := InputBindings.new()
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A  # bottom = Xbox A / PS Cross / Deck A
	eq(b.actions_for(ev), [&"confirm"])
	ev.button_index = JOY_BUTTON_B  # right
	eq(b.actions_for(ev), [&"cancel"])
	ev.button_index = JOY_BUTTON_X  # left = Xbox X = MENU
	eq(b.actions_for(ev), [&"menu"])
	ev.button_index = JOY_BUTTON_Y  # top = Xbox Y = REPEAT (A-03)
	eq(b.actions_for(ev), [&"repeat"])
	ev.button_index = JOY_BUTTON_BACK  # Select = SPEED (A-03)
	eq(b.actions_for(ev), [&"speed"])
	ev.button_index = JOY_BUTTON_START
	eq(b.actions_for(ev), [&"pause"])

func test_pad_nintendo_layout() -> void:
	eq(InputBindings.layout_for_pad_name("Nintendo Switch Pro Controller"), InputBindings.PAD_NINTENDO)
	eq(InputBindings.layout_for_pad_name("Xbox Series Controller"), InputBindings.PAD_CONVENTIONAL)
	eq(InputBindings.layout_for_pad_name("PS5 Controller"), InputBindings.PAD_CONVENTIONAL)
	eq(InputBindings.layout_for_pad_name("Steam Deck"), InputBindings.PAD_CONVENTIONAL)
	var b := InputBindings.new()
	b.set_pad_layout(InputBindings.PAD_NINTENDO)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_B  # right = Nintendo A
	eq(b.actions_for(ev), [&"confirm"])
	ev.button_index = JOY_BUTTON_A  # bottom = Nintendo B
	eq(b.actions_for(ev), [&"cancel"])
	var k := InputEventKey.new(); k.physical_keycode = KEY_Z
	eq(b.actions_for(k), [&"confirm"], "keyboard untouched by pad layout")

func test_swap_confirm_cancel_toggle() -> void:
	var b := InputBindings.new()
	b.set_swap_confirm_cancel(true)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	eq(b.actions_for(ev), [&"cancel"])
	ev.button_index = JOY_BUTTON_B
	eq(b.actions_for(ev), [&"confirm"])
	var k := InputEventKey.new(); k.physical_keycode = KEY_ENTER
	eq(b.actions_for(k), [&"confirm"], "keyboard not swapped")
	eq(b.confirm_glyph(&"gamepad"), "B")
	b.set_swap_confirm_cancel(false)
	ev.button_index = JOY_BUTTON_A
	eq(b.actions_for(ev), [&"confirm"])
	# survives the settings roundtrip
	b.set_swap_confirm_cancel(true)
	var d = JSON.parse_string(JSON.stringify(b.to_dict()))
	var b2 := InputBindings.new(); b2.swap_confirm_cancel = true; b2.from_dict(d)
	ev.button_index = JOY_BUTTON_A
	eq(b2.actions_for(ev), [&"cancel"])

func test_keyboard_defaults_per_ruling() -> void:
	var b := InputBindings.new()
	var want := {KEY_ENTER: [&"confirm"], KEY_Z: [&"confirm"], KEY_ESCAPE: [&"cancel"], KEY_X: [&"cancel"],
		KEY_P: [&"pause"], KEY_A: [&"page_l"], KEY_S: [&"page_r"], KEY_R: [&"repeat"], KEY_TAB: [&"speed"]}
	for code in want:
		var k := InputEventKey.new(); k.physical_keycode = code
		eq(b.actions_for(k), want[code], OS.get_keycode_string(code))

func test_esc_pauses_only_in_idle_field() -> void:
	var b := InputBindings.new()
	var k := InputEventKey.new(); k.physical_keycode = KEY_ESCAPE
	eq(b.actions_for(k), [&"cancel"], "menus/battle: Esc is CANCEL only")
	eq(b.actions_for(k, InputBindings.CTX_FIELD_IDLE), [&"cancel", &"pause"], "field, nothing open: also PAUSE")
	var d = JSON.parse_string(JSON.stringify(b.to_dict()))
	var b2 := InputBindings.new(); b2.from_dict(d)
	eq(b2.actions_for(k, InputBindings.CTX_FIELD_IDLE), [&"cancel", &"pause"], "ctx survives settings")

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
	e.physical_keycode = KEY_ENTER
	eq(b.actions_for(e), [], "old confirm key dropped")
	# JSON roundtrip (settings file stores numbers as floats)
	var d = JSON.parse_string(JSON.stringify(b.to_dict()))
	var b2 := InputBindings.new()
	b2.from_dict(d)
	e.physical_keycode = KEY_X
	eq(b2.actions_for(e), [&"confirm"])
	var pad := InputEventJoypadButton.new(); pad.button_index = JOY_BUTTON_A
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
