## Local filesystem backend. Atomic writes (temp + rename). Root dirs injectable for tests.
class_name LocalSaveBackend
extends SaveBackend

var sync_dir := SYNC_DIR
var local_dir := LOCAL_DIR

func _init(sync_root: String = SYNC_DIR, local_root: String = LOCAL_DIR) -> void:
	sync_dir = sync_root
	local_dir = local_root

func path_of(id: String) -> String:
	return (sync_dir if is_synced(id) else local_dir).path_join(id + ".json")

func list_slots() -> PackedStringArray:
	var out: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(sync_dir):
		return out
	for f in DirAccess.get_files_at(sync_dir):
		if f.begins_with("slot_") and f.ends_with(".json"):
			out.append(f.trim_suffix(".json"))
	out.sort()
	return out

func exists(id: String) -> bool:
	return FileAccess.file_exists(path_of(id))

func read(id: String) -> String:
	return AtomicFile.read_text(path_of(id))

func write(id: String, text: String) -> Error:
	return AtomicFile.write_text(path_of(id), text)

func remove(id: String) -> Error:
	if not exists(id):
		return OK
	return DirAccess.remove_absolute(path_of(id))
