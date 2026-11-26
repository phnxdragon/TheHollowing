## Device -> abstract action bindings (Pass 11 §6). Pure, no node deps.
## Actions: up/down/left/right, CONFIRM, CANCEL, MENU, PAGE_L, PAGE_R, PAUSE, REPEAT, SPEED (A-03).
## Defaults per the SL rulings on M1-07 batch 2 (Pass 11 §6; decisions log 2026-11-26):
##  - Keyboard: Enter/Z CONFIRM, Esc/X CANCEL, P PAUSE, Q/E PAGE_L/PAGE_R (K1), C MENU (P1),
##    R REPEAT, Tab SPEED; arrows AND WASD move (K1, one map, no presets). Esc doubles as PAUSE only in the field with nothing open (context
##    binding "ctx": "field_idle"). All rebindable.
##  - Gamepads: Xbox/PlayStation/Deck ("conventional"): CONFIRM bottom, CANCEL right.
##    Nintendo layout: CONFIRM right (its A), CANCEL bottom (its B). MENU top and REPEAT
##    left on every layout (P1: the Pass 11 §6 letters are SNES positions).
##  - Options toggle `swap_confirm_cancel` swaps the CONFIRM/CANCEL pad buttons.
## Godot's JOY_BUTTON_A/B/X/Y are POSITIONS (bottom/right/left/top).
## Binding descriptors (JSON-safe): {"k": physical_keycode[, "ctx": context]} | {"jb": button}
## | {"ja": axis, "s": -1|1}. Stored in the non-synced settings file.
class_name InputBindings
extends RefCounted

const ACTIONS: Array[StringName] = [
	&"up", &"down", &"left", &"right",
	&"confirm", &"cancel", &"menu", &"page_l", &"page_r", &"pause",
	&"repeat", &"speed",
]
const AXIS_DEADZONE := 0.5
const PAD_CONVENTIONAL := &"conventional"
const PAD_NINTENDO := &"nintendo"
## Context in which Esc also means PAUSE (field, nothing open).
const CTX_FIELD_IDLE := "field_idle"

## Pad face buttons by action name for a layout. Positions: A bottom, B right, X left, Y top.
static func pad_faces(layout: StringName) -> Dictionary:
	if layout == PAD_NINTENDO:
		# Nintendo labels: A right, B bottom, X top, Y left.
		return {&"confirm": JOY_BUTTON_B, &"cancel": JOY_BUTTON_A, &"menu": JOY_BUTTON_Y, &"repeat": JOY_BUTTON_X}
	# Xbox / PlayStation / Deck: CONFIRM bottom, CANCEL right.
	# P1 (SL 2026-11-26): MENU top and REPEAT left on EVERY layout (SNES X/Y positions).
	return {&"confirm": JOY_BUTTON_A, &"cancel": JOY_BUTTON_B, &"menu": JOY_BUTTON_Y, &"repeat": JOY_BUTTON_X}

static func defaults(layout: StringName = PAD_CONVENTIONAL, swap_confirm_cancel: bool = false) -> Dictionary:
	var f := pad_faces(layout)
	var conf: int = f[&"confirm"]
	var canc: int = f[&"cancel"]
	if swap_confirm_cancel:
		var t := conf; conf = canc; canc = t
	return {
		# K1: arrows and WASD both move by default (no presets).
		&"up": [{"k": KEY_UP}, {"k": KEY_W}, {"jb": JOY_BUTTON_DPAD_UP}, {"ja": JOY_AXIS_LEFT_Y, "s": -1}],
		&"down": [{"k": KEY_DOWN}, {"k": KEY_S}, {"jb": JOY_BUTTON_DPAD_DOWN}, {"ja": JOY_AXIS_LEFT_Y, "s": 1}],
		&"left": [{"k": KEY_LEFT}, {"k": KEY_A}, {"jb": JOY_BUTTON_DPAD_LEFT}, {"ja": JOY_AXIS_LEFT_X, "s": -1}],
		&"right": [{"k": KEY_RIGHT}, {"k": KEY_D}, {"jb": JOY_BUTTON_DPAD_RIGHT}, {"ja": JOY_AXIS_LEFT_X, "s": 1}],
		&"confirm": [{"k": KEY_ENTER}, {"k": KEY_Z}, {"jb": conf}],
		&"cancel": [{"k": KEY_ESCAPE}, {"k": KEY_X}, {"jb": canc}],
		&"menu": [{"k": KEY_C}, {"jb": f[&"menu"]}],
		&"page_l": [{"k": KEY_Q}, {"jb": JOY_BUTTON_LEFT_SHOULDER}],
		&"page_r": [{"k": KEY_E}, {"jb": JOY_BUTTON_RIGHT_SHOULDER}],
		&"pause": [{"k": KEY_P}, {"k": KEY_ESCAPE, "ctx": CTX_FIELD_IDLE}, {"jb": JOY_BUTTON_START}],
		# A-03: Y = REPEAT, Select = SPEED (button table); keyboard R / Tab (ruling).
		&"repeat": [{"k": KEY_R}, {"jb": f[&"repeat"]}],
		&"speed": [{"k": KEY_TAB}, {"jb": JOY_BUTTON_BACK}],
	}

## Which pad layout a controller name implies (input layer only; UI never asks).
static func layout_for_pad_name(pad_name: String) -> StringName:
	var n := pad_name.to_lower()
	for k in ["nintendo", "switch", "pro controller", "joy-con", "joycon"]:
		if k in n:
			return PAD_NINTENDO
	return PAD_CONVENTIONAL

var map: Dictionary = {}

var pad_layout: StringName = PAD_CONVENTIONAL
var swap_confirm_cancel := false

func _init() -> void:
	reset_defaults()

func reset_defaults() -> void:
	map = defaults(pad_layout, swap_confirm_cancel)

## Options toggle (ruling, Pass 11 §6): swap the CONFIRM and CANCEL pad buttons.
## Keyboard keys are untouched (they are rebound individually).
func set_swap_confirm_cancel(on: bool) -> void:
	if on == swap_confirm_cancel:
		return
	swap_confirm_cancel = on
	var c := (map[&"confirm"] as Array).filter(func(x): return x.has("jb"))
	var x := (map[&"cancel"] as Array).filter(func(b): return b.has("jb"))
	map[&"confirm"] = (map[&"confirm"] as Array).filter(func(b): return not b.has("jb")) + x
	map[&"cancel"] = (map[&"cancel"] as Array).filter(func(b): return not b.has("jb")) + c

## Switch the face-button defaults for a pad layout, keeping keyboard bindings.
func set_pad_layout(layout: StringName) -> void:
	if layout == pad_layout:
		return
	var old := pad_faces(pad_layout)
	var neu := pad_faces(layout)
	pad_layout = layout
	var swapped := swap_confirm_cancel
	if swapped:
		set_swap_confirm_cancel(false)
	for a in old:
		var arr: Array = map[a]
		for i in arr.size():
			if arr[i].has("jb") and int(arr[i]["jb"]) == int(old[a]):
				arr[i] = {"jb": neu[a]}
	if swapped:
		set_swap_confirm_cancel(true)

static func kind_of(b: Dictionary) -> String:
	if b.has("k"): return "key"
	if b.has("jb") or b.has("ja"): return "pad"
	return ""

## Replace every binding of one device kind ("key" or "pad") for `action`.
## A binding moved onto `action` is removed from any other action (no double binds).
func rebind(action: StringName, kind: String, bindings: Array) -> void:
	assert(action in ACTIONS)
	for b in bindings:
		for a in map:
			map[a] = (map[a] as Array).filter(func(x): return not _same(x, b))
	var kept := (map[action] as Array).filter(func(x): return kind_of(x) != kind)
	kept.append_array(bindings)
	map[action] = kept

static func _same(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("k", -1)) == int(b.get("k", -1)) and int(a.get("jb", -1)) == int(b.get("jb", -1)) \
		and int(a.get("ja", -1)) == int(b.get("ja", -1)) and int(a.get("s", 0)) == int(b.get("s", 0))

## Which actions an event maps to (pressed state is the caller's business).
## `ctx` enables context bindings (e.g. Esc = PAUSE in "field_idle").
func actions_for(ev: InputEvent, ctx: String = "") -> Array[StringName]:
	var out: Array[StringName] = []
	for a in ACTIONS:
		for b in map[a]:
			if b.has("ctx") and String(b["ctx"]) != ctx:
				continue
			if _matches(b, ev):
				out.append(a)
				break
	return out

static func _matches(b: Dictionary, ev: InputEvent) -> bool:
	if b.has("k") and ev is InputEventKey:
		return int((ev as InputEventKey).physical_keycode) == int(b["k"])
	if b.has("jb") and ev is InputEventJoypadButton:
		return int((ev as InputEventJoypadButton).button_index) == int(b["jb"])
	if b.has("ja") and ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		return int(m.axis) == int(b["ja"]) and signf(m.axis_value) == float(b["s"])
	return false

static func to_event(b: Dictionary) -> InputEvent:
	if b.has("k"):
		var e := InputEventKey.new(); e.physical_keycode = int(b["k"]); return e
	if b.has("jb"):
		var j := InputEventJoypadButton.new(); j.button_index = int(b["jb"]); return j
	var m := InputEventJoypadMotion.new(); m.axis = int(b["ja"]); m.axis_value = float(b["s"]); return m

## JSON-safe form for the settings file.
func to_dict() -> Dictionary:
	var d := {}
	for a in ACTIONS:
		d[String(a)] = map[a]
	return d

## Load from settings; unknown actions ignored, missing actions keep defaults.
func from_dict(d: Dictionary) -> void:
	reset_defaults()
	for a in ACTIONS:
		if d.has(String(a)) and d[String(a)] is Array:
			var arr: Array = []
			for b in d[String(a)]:
				if b is Dictionary and kind_of(b) != "":
					var c := {}
					for k in b: c[k] = String(b[k]) if k == "ctx" else int(b[k])
					arr.append(c)
			map[a] = arr

## PLACEHOLDER glyph text for {CONFIRM} (final art is a UI tile per platform; gap logged).
## Gamepad: the label of the confirm button on that pad ("A", or "B" when swapped).
## Keyboard: the first bound key's name, <= 3 (Enter -> "ENT").
func confirm_glyph(device: StringName) -> String:
	if device == &"gamepad":
		return "B" if swap_confirm_cancel else "A"
	for b in map.get(&"confirm", []):
		if b.has("k"):
			var n := OS.get_keycode_string(int(b["k"]))
			return n.substr(0, 3).to_upper()
	return "A"
