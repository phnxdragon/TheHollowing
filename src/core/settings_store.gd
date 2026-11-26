## Device-local settings file (Pass 11 §5): kept apart from save slots and NEVER synced.
## Holds input rebinding, handedness, text speed, aspect, volume, device id, and
## per-slot last-synced counters. JSON, atomic writes. Pure (path injectable for tests).
class_name SettingsStore
extends RefCounted

const DEFAULT_PATH := "user://local/settings.json"
const VERSION := 1

var path: String
var data: Dictionary = {}

static var _shared: SettingsStore

## The one live settings file (shared by GameInput, GameSave, Options).
static func shared() -> SettingsStore:
	if _shared == null:
		_shared = SettingsStore.new().load_or_default()
	return _shared

func _init(p: String = DEFAULT_PATH) -> void:
	path = p

func load_or_default() -> SettingsStore:
	data = {}
	var txt := AtomicFile.read_text(path)
	if txt != "":
		var v = JSON.parse_string(txt)
		if v is Dictionary:
			data = v
	data["version"] = VERSION
	if not data.has("device_id") or String(data["device_id"]) == "":
		data["device_id"] = _new_device_id()
	return self

func get_value(key: String, default_value = null):
	return data.get(key, default_value)

func set_value(key: String, v) -> void:
	data[key] = v

func save() -> Error:
	return AtomicFile.write_text(path, JSON.stringify(data, "  ", true))

static func _new_device_id() -> String:
	var c := Crypto.new()
	return c.generate_random_bytes(16).hex_encode()
