## Autoload: device -> abstract action layer (Pass 11 §6). UI/battle read only
## these actions, never a device. M0 stub: action names + keyboard defaults.
## Full mapping, gamepad, touch layer, PC touch emulation and rebinding: M0 task 3.
extends Node

const ACTIONS: Array[StringName] = [
	&"up", &"down", &"left", &"right",
	&"confirm", &"cancel", &"menu", &"page_l", &"page_r", &"pause",
]

const _DEFAULT_KEYS := {
	&"up": KEY_UP, &"down": KEY_DOWN, &"left": KEY_LEFT, &"right": KEY_RIGHT,
	&"confirm": KEY_Z, &"cancel": KEY_X, &"menu": KEY_C,
	&"page_l": KEY_A, &"page_r": KEY_S, &"pause": KEY_ENTER,
}

func _ready() -> void:
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		var ev := InputEventKey.new()
		ev.physical_keycode = _DEFAULT_KEYS[a]
		InputMap.action_add_event(a, ev)

func pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action)

func held(action: StringName) -> bool:
	return Input.is_action_pressed(action)
