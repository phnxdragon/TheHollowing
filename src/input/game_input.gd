## Autoload: device -> abstract action layer (Pass 11 §6, binding).
## UI, menus, field and battle read ONLY these actions (pressed/held/repeat) plus the
## `pointer_select` signal (a tapped list row). They never read a device; a CI test
## (tests/unit/test_input.gd) greps src/ui, src/battle, src/field for device APIs.
## Devices: keyboard + gamepad via InputMap (rebindable, stored in the NON-synced
## settings file), touch via TouchLayer (injects actions), PC touch emulation via
## `input_devices/pointing/emulate_touch_from_mouse` (mouse acts as a finger).
extends Node

signal pointer_select(index: int)
signal pointer_image(pos: Vector2i)
signal input_kind_changed(kind: StringName)

const ACTIONS := InputBindings.ACTIONS
const SETTINGS_KEY := "input_bindings"

var bindings := InputBindings.new()
## &"touch" or &"press" (gamepad/keyboard). Text uses it for `· touch`/`· press` boxes.
var input_kind: StringName = &"press"
## Last press device, for the {CONFIRM} glyph: &"keyboard" or &"gamepad".
var press_device: StringName = &"keyboard"
## Thumb column side: &"right" (default) or &"left" (Pass 11 §6).
var handedness: StringName = &"right"
## Input context set by the field/menu owner. "field_idle" makes Esc also PAUSE
## (SL ruling, Pass 11 §6: only in the field when nothing is open to cancel).
var context: String = ""

func _ready() -> void:
	var s := SettingsStore.shared()
	bindings.swap_confirm_cancel = bool(s.get_value("swap_confirm_cancel", false))
	var saved = s.get_value(SETTINGS_KEY)
	if saved is Dictionary:
		bindings.from_dict(saved)
	handedness = StringName(s.get_value("handedness", "right"))
	if OS.has_feature("mobile"):
		input_kind = &"touch"
	Input.joy_connection_changed.connect(_on_joy)
	for d in Input.get_connected_joypads():
		_on_joy(d, true)
	apply()

## Platform pad convention (ruling): Nintendo-layout pads put CONFIRM on their A (right).
func _on_joy(device: int, connected: bool) -> void:
	if connected:
		var l := InputBindings.layout_for_pad_name(Input.get_joy_name(device))
		if l != bindings.pad_layout:
			bindings.set_pad_layout(l)
			apply()

## Options toggle: swap CONFIRM and CANCEL on pads. UI calls this; it never reads devices.
func set_swap_confirm_cancel(on: bool) -> void:
	bindings.set_swap_confirm_cancel(on)
	apply()
	SettingsStore.shared().set_value("swap_confirm_cancel", on)
	_persist()

## Push bindings into Godot's InputMap (the only place devices meet actions).
func apply() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a, InputBindings.AXIS_DEADZONE)
		for b in bindings.map[a]:
			if b.has("ctx"):
				continue   # context bindings are resolved in _input
			InputMap.action_add_event(a, InputBindings.to_event(b))

func rebind(action: StringName, kind: String, new_bindings: Array) -> void:
	bindings.rebind(action, kind, new_bindings)
	apply()
	_persist()

func reset_bindings() -> void:
	bindings.reset_defaults()
	apply()
	_persist()

func set_handedness(side: StringName) -> void:
	handedness = side
	SettingsStore.shared().set_value("handedness", String(side))
	SettingsStore.shared().save()

func _persist() -> void:
	SettingsStore.shared().set_value(SETTINGS_KEY, bindings.to_dict())
	SettingsStore.shared().save()

func _input(ev: InputEvent) -> void:
	var k := input_kind
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		k = &"touch"
	elif ev is InputEventKey:
		k = &"press"
		press_device = &"keyboard"
	elif ev is InputEventJoypadButton:
		k = &"press"
		press_device = &"gamepad"
	elif ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) > InputBindings.AXIS_DEADZONE:
		k = &"press"
	if k != input_kind:
		input_kind = k
		input_kind_changed.emit(k)
	if context != "" and ev.is_pressed() and not ev.is_echo():
		for a in bindings.actions_for(ev, context):
			for b in bindings.map[a]:
				if b.has("ctx") and InputBindings._matches(b, ev):
					inject_tap(a)
					break

## Touch layer entry point: fire an abstract action as if a button was pressed.
func inject(action: StringName, is_pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = is_pressed
	Input.parse_input_event(e)

func inject_tap(action: StringName) -> void:
	inject(action, true)
	inject(action, false)

func select(index: int) -> void:
	pointer_select.emit(index)

func image_tap(pos: Vector2i) -> void:
	pointer_image.emit(pos)

## {CONFIRM} text for press-tutorial boxes (Pass 7 §7: the platform's confirm glyph, <= 3 chars).
func confirm_glyph() -> String:
	return bindings.confirm_glyph(press_device)

# --- the read API for UI/battle/field -------------------------------------------
func pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action)

func released(action: StringName) -> bool:
	return Input.is_action_just_released(action)

func held(action: StringName) -> bool:
	return Input.is_action_pressed(action)
