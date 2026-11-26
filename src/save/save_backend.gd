## Save storage interface (Pass 11 §5). Game code talks to GameSave, GameSave talks to a
## backend. LocalSaveBackend now; ICloudSaveBackend (iCloud first, Brad 2026-11-25) later
## with the same interface. Ids: "slot_001"... (manual, unlimited; UI shows 99),
## "suspend", "checkpoint".
class_name SaveBackend
extends RefCounted

const SYNC_DIR := "user://saves"    # one self-contained file per manual slot (cloud-synced)
const LOCAL_DIR := "user://local"   # device-only: settings, suspend, checkpoint

static func slot_id(n: int) -> String:
	return "slot_%03d" % n

## Manual slots sync; suspend and checkpoint stay on the device (see docs/save-format.md).
static func is_synced(id: String) -> bool:
	return id.begins_with("slot_")

func list_slots() -> PackedStringArray: return []
func exists(_id: String) -> bool: return false
func read(_id: String) -> String: return ""
func write(_id: String, _text: String) -> Error: return ERR_UNAVAILABLE
func remove(_id: String) -> Error: return ERR_UNAVAILABLE
