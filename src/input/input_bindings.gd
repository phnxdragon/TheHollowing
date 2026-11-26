## Device -> abstract action bindings (Pass 11 §6). Pure, no node deps.
## Actions: up/down/left/right, CONFIRM, CANCEL, MENU, PAGE_L, PAGE_R, PAUSE, REPEAT, SPEED (A-03).
## Gamepad defaults use SNES *physical* positions (§6 table: A=Confirm is the right
## face button, B=Cancel bottom, X=Menu top, Y=REPEAT, Select=SPEED, L/R page, Start pause).
## Platform glyphs are G5 (open, pass11-gap-review); positions here are rebindable.
## Binding descriptors (JSON-safe): {"k": physical_keycode} | {"jb": button}
## | {"ja": axis, "s": -1|1}. Stored in the non-synced settings file.
class_name InputBindings
extends RefCounted

const ACTIONS: Array[StringName] = [
	&"up", &"down", &"left", &"right",
	&"confirm", &"cancel", &"menu", &"page_l", &"page_r", &"pause",
	&"repeat", &"speed",
]
const AXIS_DEADZONE := 0.5

static func defaults() -> Dictionary:
	return {
		&"up": [{"k": KEY_UP}, {"k": KEY_W}, {"jb": JOY_BUTTON_DPAD_UP}, {"ja": JOY_AXIS_LEFT_Y, "s": -1}],
		&"down": [{"k": KEY_DOWN}, {"k": KEY_S}, {"jb": JOY_BUTTON_DPAD_DOWN}, {"ja": JOY_AXIS_LEFT_Y, "s": 1}],
		&"left": [{"k": KEY_LEFT}, {"k": KEY_A}, {"jb": JOY_BUTTON_DPAD_LEFT}, {"ja": JOY_AXIS_LEFT_X, "s": -1}],
		&"right": [{"k": KEY_RIGHT}, {"k": KEY_D}, {"jb": JOY_BUTTON_DPAD_RIGHT}, {"ja": JOY_AXIS_LEFT_X, "s": 1}],
		&"confirm": [{"k": KEY_Z}, {"k": KEY_SPACE}, {"jb": JOY_BUTTON_B}],
		&"cancel": [{"k": KEY_X}, {"k": KEY_BACKSPACE}, {"jb": JOY_BUTTON_A}],
		&"menu": [{"k": KEY_C}, {"jb": JOY_BUTTON_Y}],
		&"page_l": [{"k": KEY_Q}, {"jb": JOY_BUTTON_LEFT_SHOULDER}],
		&"page_r": [{"k": KEY_E}, {"jb": JOY_BUTTON_RIGHT_SHOULDER}],
		&"pause": [{"k": KEY_ENTER}, {"k": KEY_ESCAPE}, {"jb": JOY_BUTTON_START}],
		# A-03 (Pass 11 §6 button table): Y = REPEAT (SNES Y = left face = Godot X),
		# Select = SPEED. Keyboard keys: the bible only says "rebindable"; R / V are
		# DEV defaults (gap G-KB-A03, listed in docs/conflicts.md), rebindable.
		&"repeat": [{"k": KEY_R}, {"jb": JOY_BUTTON_X}],
		&"speed": [{"k": KEY_V}, {"jb": JOY_BUTTON_BACK}],
	}

var map: Dictionary = {}

func _init() -> void:
	reset_defaults()

func reset_defaults() -> void:
	map = defaults()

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
func actions_for(ev: InputEvent) -> Array[StringName]:
	var out: Array[StringName] = []
	for a in ACTIONS:
		for b in map[a]:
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
					for k in b: c[k] = int(b[k])
					arr.append(c)
			map[a] = arr

## PLACEHOLDER glyph text for {CONFIRM} (final art is a UI tile per platform; gap logged).
## Gamepad: the SNES name of the confirm button ("A"). Keyboard: the first bound key's name, <= 3.
func confirm_glyph(device: StringName) -> String:
	if device == &"gamepad":
		return "A"
	for b in map.get(&"confirm", []):
		if b.has("k"):
			var n := OS.get_keycode_string(int(b["k"]))
			return n.substr(0, 3).to_upper()
	return "A"
