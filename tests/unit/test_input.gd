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

## Pass 11 §6 rulings (log 2026-11-26) + P1: Godot JOY_BUTTON_A/B/X/Y are positions
## (bottom/right/left/top). Only CONFIRM/CANCEL depend on the pad layout and the swap toggle;
## MENU = top (JOY_BUTTON_Y) and REPEAT = left (JOY_BUTTON_X) on every pad.
func _pad_actions(b: InputBindings) -> Dictionary:
	var out := {}
	for btn in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK, JOY_BUTTON_START]:
		var ev := InputEventJoypadButton.new(); ev.button_index = btn
		out[btn] = b.actions_for(ev)
	return out

func test_pad_layouts_and_swap_all_four_cases() -> void:
	# [layout, swap] -> expected (bottom, right)
	var cases := [
		[InputBindings.PAD_CONVENTIONAL, false, &"confirm", &"cancel"],
		[InputBindings.PAD_CONVENTIONAL, true, &"cancel", &"confirm"],
		[InputBindings.PAD_NINTENDO, false, &"cancel", &"confirm"],
		[InputBindings.PAD_NINTENDO, true, &"confirm", &"cancel"],
	]
	for c in cases:
		var b := InputBindings.new()
		b.set_pad_layout(c[0])
		b.set_swap_confirm_cancel(c[1])
		var m := _pad_actions(b)
		var tag := "%s swap=%s" % [c[0], c[1]]
		eq(m[JOY_BUTTON_A], [c[2]], tag + " bottom")
		eq(m[JOY_BUTTON_B], [c[3]], tag + " right")
		eq(m[JOY_BUTTON_Y], [&"menu"], tag + " top = MENU (P1)")
		eq(m[JOY_BUTTON_X], [&"repeat"], tag + " left = REPEAT (P1, A-03 SNES Y)")
		eq(m[JOY_BUTTON_BACK], [&"speed"], tag + " Select = SPEED")
		eq(m[JOY_BUTTON_START], [&"pause"], tag)
		# defaults() built directly for the same case agree with the live toggles
		var d := InputBindings.new(); d.map = InputBindings.defaults(c[0], c[1])
		eq(_pad_actions(d), m, tag + " defaults() == toggled")

func test_pad_layout_detection_by_name() -> void:
	eq(InputBindings.layout_for_pad_name("Nintendo Switch Pro Controller"), InputBindings.PAD_NINTENDO)
	eq(InputBindings.layout_for_pad_name("Xbox Series Controller"), InputBindings.PAD_CONVENTIONAL)
	eq(InputBindings.layout_for_pad_name("PS5 Controller"), InputBindings.PAD_CONVENTIONAL)
	eq(InputBindings.layout_for_pad_name("Steam Deck"), InputBindings.PAD_CONVENTIONAL)

## G-05 (L4365, L3878 wording): CONFIRM is A (right face) on Nintendo layouts, and the
## bottom face on Xbox and PlayStation. Godot JOY_BUTTON_B is the right face, JOY_BUTTON_A the bottom.
func test_confirm_is_nintendo_right_face_and_xbox_playstation_bottom() -> void:
	var n := InputBindings.new()
	n.set_pad_layout(InputBindings.PAD_NINTENDO)
	eq(InputBindings.pad_faces(InputBindings.PAD_NINTENDO)[&"confirm"], JOY_BUTTON_B, "Nintendo A = right face")
	var evb := InputEventJoypadButton.new(); evb.button_index = JOY_BUTTON_B
	eq(n.actions_for(evb), [&"confirm"])
	for layout_name in ["Xbox Series Controller", "PS5 Controller", "DualSense Wireless Controller"]:
		eq(InputBindings.layout_for_pad_name(layout_name), InputBindings.PAD_CONVENTIONAL, layout_name)
	var x := InputBindings.new()
	x.set_pad_layout(InputBindings.PAD_CONVENTIONAL)
	eq(InputBindings.pad_faces(InputBindings.PAD_CONVENTIONAL)[&"confirm"], JOY_BUTTON_A, "Xbox/PS bottom face")
	var eva := InputEventJoypadButton.new(); eva.button_index = JOY_BUTTON_A
	eq(x.actions_for(eva), [&"confirm"])

func test_swap_toggle_leaves_keyboard_and_survives_settings() -> void:
	var b := InputBindings.new()
	b.set_swap_confirm_cancel(true)
	var k := InputEventKey.new(); k.physical_keycode = KEY_ENTER
	eq(b.actions_for(k), [&"confirm"], "keyboard not swapped")
	eq(b.confirm_glyph(&"gamepad"), "B")
	var d = JSON.parse_string(JSON.stringify(b.to_dict()))
	var b2 := InputBindings.new(); b2.swap_confirm_cancel = true; b2.from_dict(d)
	var ev := InputEventJoypadButton.new(); ev.button_index = JOY_BUTTON_A
	eq(b2.actions_for(ev), [&"cancel"])

## Rulings + K1 (Q/E paging, arrows and WASD both move) + P1 (C = MENU).
func test_keyboard_defaults_per_ruling() -> void:
	var b := InputBindings.new()
	var want := {KEY_ENTER: [&"confirm"], KEY_Z: [&"confirm"], KEY_ESCAPE: [&"cancel"], KEY_X: [&"cancel"],
		KEY_P: [&"pause"], KEY_Q: [&"page_l"], KEY_E: [&"page_r"], KEY_R: [&"repeat"], KEY_TAB: [&"speed"],
		KEY_C: [&"menu"], KEY_UP: [&"up"], KEY_W: [&"up"], KEY_LEFT: [&"left"], KEY_A: [&"left"],
		KEY_DOWN: [&"down"], KEY_S: [&"down"], KEY_RIGHT: [&"right"], KEY_D: [&"right"]}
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

func test_game_over_rows_tap_highlighted_confirms_other_moves() -> void:
	# G-02 / UI/UX: WAKE AT CHECKPOINT (row 0) and LOAD SAVE (row 1).
	var c := ThumbColumn.new()
	c.rows_per_page = 5
	c.set_items(2, 0)
	eq(c.tap_row(0), {"action": &"confirm"}, "tap on the highlighted row confirms")
	c.set_items(2, 0)
	eq(c.tap_row(1), {"select": 1}, "tap on the other row moves the highlight")
	eq(c.highlighted, 1)
	eq(c.tap_row(1), {"action": &"confirm"}, "second tap on the new highlight confirms")
	eq(c.tap_row(3), {}, "taps on empty rows do nothing")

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
	eq(c.can_page_l(), false, "PAGE_L greyed on the first page")
	eq(c.tap_footer(0), {"deny": true, "action": &"page_l"})
	eq(c.can_page_r(), true)
	eq(c.tap_footer(1), {"action": &"page_r"})
	eq(c.tap_footer(2), {"action": &"cancel"}, "Back = CANCEL")
	c.set_highlight(11)
	eq(c.page, 2)
	eq(c.visible_rows(), 2)
	eq(c.can_page_r(), false, "PAGE_R greyed on the last page")
	eq(c.tap_footer(1), {"deny": true, "action": &"page_r"})
	eq(c.can_page_l(), true)
	eq(c.tap_footer(0), {"action": &"page_l"})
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

## UI/UX Lead's machine-readable map (docs/ui/spec/input-map.json, batch 4) must match
## InputBindings.defaults() for both pad layouts x both swap states (single source check).
const _PAD_NAMES := {
	"JOY_BUTTON_A": JOY_BUTTON_A, "JOY_BUTTON_B": JOY_BUTTON_B, "JOY_BUTTON_X": JOY_BUTTON_X,
	"JOY_BUTTON_Y": JOY_BUTTON_Y, "JOY_BUTTON_START": JOY_BUTTON_START, "JOY_BUTTON_BACK": JOY_BUTTON_BACK,
	"JOY_BUTTON_LEFT_SHOULDER": JOY_BUTTON_LEFT_SHOULDER, "JOY_BUTTON_RIGHT_SHOULDER": JOY_BUTTON_RIGHT_SHOULDER,
	"JOY_BUTTON_DPAD_UP": JOY_BUTTON_DPAD_UP, "JOY_BUTTON_DPAD_DOWN": JOY_BUTTON_DPAD_DOWN,
	"JOY_BUTTON_DPAD_LEFT": JOY_BUTTON_DPAD_LEFT, "JOY_BUTTON_DPAD_RIGHT": JOY_BUTTON_DPAD_RIGHT,
}

func test_defaults_match_ui_input_map_json() -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/ui/spec/input-map.json"))
	eq(spec.size() > 0, true, "input-map.json parses")
	var acts: Dictionary = spec.actions
	eq(acts.size(), InputBindings.ACTIONS.size(), "same action set")
	for layout in [InputBindings.PAD_CONVENTIONAL, InputBindings.PAD_NINTENDO]:
		for swap in [false, true]:
			var m := InputBindings.defaults(layout, swap)
			var tag := "%s swap=%s" % [layout, swap]
			for name in acts:
				var a := StringName(String(name).to_lower())
				check(m.has(a), tag + " has " + a)
				if not m.has(a):
					continue
				var row: Dictionary = acts[name]
				# keyboard: plain keys in order, plus "Key (context)" entries as ctx bindings
				var keys: Array = []
				var ctx_keys: Array = []
				for b in m[a]:
					if b.has("k"):
						(ctx_keys if b.has("ctx") else keys).append(OS.get_keycode_string(int(b.k)))
				var want_keys: Array = []
				var want_ctx: Array = []
				for k in row.keys:
					if " (" in String(k):
						want_ctx.append(String(k).get_slice(" (", 0))
					else:
						want_keys.append(String(k))
				eq(keys, want_keys, tag + " " + a + " keys")
				eq(ctx_keys, want_ctx, tag + " " + a + " context keys")
				# pad button: layout override, then the CONFIRM/CANCEL swap
				var pad_name := String(row.pad_godot)
				if layout == InputBindings.PAD_NINTENDO and row.has("nintendo_godot"):
					pad_name = String(row.nintendo_godot)
				if swap and a in [&"confirm", &"cancel"]:
					var other: Dictionary = acts["CANCEL" if a == &"confirm" else "CONFIRM"]
					pad_name = String(other.nintendo_godot if layout == InputBindings.PAD_NINTENDO and other.has("nintendo_godot") else other.pad_godot)
				var pads: Array = []
				for b in m[a]:
					if b.has("jb"):
						pads.append(int(b.jb))
				eq(pads, [_PAD_NAMES[pad_name]], tag + " " + a + " pad " + pad_name)
