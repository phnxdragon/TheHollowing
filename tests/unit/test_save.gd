extends TestCase
## M0-09 save backend (Pass 11 §5). Uses a throwaway dir under user://test_tmp.

const ROOT := "user://test_tmp/save"

func _fresh() -> Node:
	_rm(ROOT)
	var gs = load("res://src/save/game_save.gd").new()
	gs.backend = LocalSaveBackend.new(ROOT + "/saves", ROOT + "/local")
	gs.settings = SettingsStore.new(ROOT + "/local/settings.json").load_or_default()
	return gs

func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)

func _state(hp: int = 69) -> Dictionary:
	var d := SaveState.empty()
	d.hero_name = "EDRIC"
	d.party = [{"id": "EDRIC", "hp": hp, "level": 3}]
	d.hunger = 2
	d.map = "TAMAR_DEV"
	d.position = [7, 12]
	return d

func test_roundtrip_checksum_and_ints() -> void:
	var d := _state()
	var h := SaveCodec.make_header("manual", d, 1, "dev", 0)
	var r := SaveCodec.decode(SaveCodec.encode(h, d))
	check(r.ok, r.error)
	eq(r.data, d)
	check(typeof(r.data.hunger) == TYPE_INT, "ints survive JSON")
	eq(r.header.utc_timestamp, "1970-01-01T00:00:00Z")
	for k in ["format_version", "utc_timestamp", "playtime_frames", "save_counter", "device_id"]:
		check(r.header.has(k), "header has " + k)

func test_tamper_fails_checksum() -> void:
	var txt := SaveCodec.encode(SaveCodec.make_header("manual", _state(), 1, "dev", 0), _state())
	var bad := txt.replace("\\\"hunger\\\":2", "\\\"hunger\\\":0")
	check(bad != txt, "tamper applied")
	eq(SaveCodec.decode(bad).error, "checksum mismatch")

func test_atomic_write_leaves_no_tmp_and_one_file_per_slot() -> void:
	var gs := _fresh()
	eq(gs.write_manual("slot_001", _state()), OK)
	eq(gs.write_manual("slot_002", _state()), OK)
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	for f in DirAccess.get_files_at(ROOT + "/saves"):
		check(not f.ends_with(".tmp"), "no temp left")
	eq(gs.next_free_slot(), "slot_003")
	gs.free()

func test_save_counter_monotonic_per_slot() -> void:
	var gs := _fresh()
	gs.write_manual("slot_001", _state())
	gs.write_manual("slot_001", _state())
	gs.write_manual("slot_001", _state())
	eq(gs.read_header("slot_001").save_counter, 3)
	gs.free()

func test_new_manual_slots_share_a_global_counter() -> void:
	var gs := _fresh()
	gs.write_manual("slot_001", _state())
	gs.write_manual("slot_002", _state())
	gs.write_manual("slot_003", _state())
	eq(int(gs.read_header("slot_001").save_counter), 1)
	eq(int(gs.read_header("slot_002").save_counter), 2)
	eq(int(gs.read_header("slot_003").save_counter), 3)
	eq(String(gs.newest_manual_slot()), "slot_003")
	gs.free()


func test_body_has_no_device_data_or_paths() -> void:
	var gs := _fresh()
	gs.write_manual("slot_001", _state())
	var txt := FileAccess.get_file_as_string(ROOT + "/saves/slot_001.json")
	var r := SaveCodec.decode(txt)
	check(not JSON.stringify(r.data).contains(String(gs.settings.get_value("device_id"))), "device id only in header")
	check(not JSON.stringify(r.data).contains("user://"), "no paths")
	gs.free()

func test_suspend_deleted_on_load() -> void:
	var gs := _fresh()
	gs.state_provider = func(): return _state(40)
	eq(gs.write_suspend(), OK)
	check(gs.has_suspend())
	check(not FileAccess.file_exists(ROOT + "/saves/suspend.json"), "suspend is device-local")
	var r: Dictionary = gs.load_suspend()
	check(r.ok)
	eq(r.data.party[0].hp, 40)
	check(gs.has_suspend(), "kept until resume succeeds")
	gs.consume_suspend()
	check(not gs.has_suspend(), "gone after a successful resume")
	check(not gs.load_suspend().ok, "can't load twice")
	gs.free()

func test_suspend_without_game_is_noop() -> void:
	var gs := _fresh()
	eq(gs.write_suspend(), ERR_UNAVAILABLE)
	check(not gs.has_suspend())
	gs.free()

func test_checkpoint_restore_only_no_healing() -> void:
	var gs := _fresh()
	var s := _state(12)
	s.chapter = 2   # D-24: from Ch 2 a checkpoint never heals (Ch 1 Warden top-up is A-01)
	s.hunger = 7
	s.mist_zones[3] = 1
	s.event_flags = {"X": 1}
	eq(gs.write_checkpoint("WARDEN", s), OK)
	var r: Dictionary = gs.load_checkpoint()
	eq(r.data, s, "exact snapshot: HP, Hunger, flags, Mist revert; nothing refilled")
	check(gs.has_checkpoint(), "wake again possible")
	eq(gs.load_checkpoint().data.party[0].hp, 12)
	gs.free()

func test_checkpoint_cleared_when_boss_falls() -> void:
	var gs := _fresh()
	gs.write_manual("slot_001", _state())
	gs.write_checkpoint("WARDEN", _state())
	gs.on_boss_defeated("ORRIN")
	check(gs.has_checkpoint(), "another boss falling keeps it")
	gs.on_boss_defeated("WARDEN")
	check(not gs.has_checkpoint(), "CC-03: cleared when its boss falls")
	eq(gs.wipe_options(), PackedStringArray(["SYS_WIPE_LOAD_SAVE"]))
	gs.free()

func test_checkpoint_rules_from_data() -> void:
	eq(load("res://src/save/game_save.gd").checkpoint_rule("WARDEN"), {"allowed": true, "location": "tamar_well_dusk"})
	for b in ["MAW", "ECHO", "ORU", "MOUTH", "ORU_P2"]:
		check(not load("res://src/save/game_save.gd").checkpoint_rule(b).allowed, b + " has no checkpoint")
	var gs := _fresh()
	eq(gs.write_checkpoint("MAW", _state()), ERR_UNAUTHORIZED)
	check(not gs.has_checkpoint())
	gs.free()

func test_wipe_options() -> void:
	var gs := _fresh()
	eq(gs.wipe_options(), PackedStringArray([]))
	gs.write_manual("slot_001", _state())
	eq(gs.wipe_options(), PackedStringArray(["SYS_WIPE_LOAD_SAVE"]))
	gs.write_checkpoint("WARDEN", _state())
	eq(gs.wipe_options(), PackedStringArray(["SYS_WIPE_WAKE_AT_CHECKPOINT", "SYS_WIPE_LOAD_SAVE"]))
	gs.free()

func test_settings_file_separate_from_slots() -> void:
	var gs := _fresh()
	gs.write_manual("slot_001", _state())
	gs.settings.save()
	for f in DirAccess.get_files_at(ROOT + "/saves"):
		check(f.begins_with("slot_"), "only slots in the synced dir: " + f)
	check(SaveBackend.is_synced("slot_007") and not SaveBackend.is_synced("suspend") and not SaveBackend.is_synced("checkpoint"))
	gs.free()

func test_conflict_never_silent() -> void:
	var a := {"save_counter": 5, "device_id": "A", "utc_timestamp": "t1"}
	var b := {"save_counter": 5, "device_id": "B", "utc_timestamp": "t2"}
	eq(SaveConflict.classify(a, b, 4), SaveConflict.Result.ASK_PLAYER, "both moved since sync")
	eq(SaveConflict.classify(a, b, 5), SaveConflict.Result.ASK_PLAYER, "same counter, different content")
	eq(SaveConflict.classify({"save_counter": 4, "device_id": "A", "utc_timestamp": "t0"}, b, 4), SaveConflict.Result.TAKE_REMOTE)
	eq(SaveConflict.classify(a, {"save_counter": 4, "device_id": "B", "utc_timestamp": "t0"}, 4), SaveConflict.Result.TAKE_LOCAL)
	eq(SaveConflict.classify(a, a, 5), SaveConflict.Result.SAME)
	eq(SaveConflict.classify({}, a, 0), SaveConflict.Result.TAKE_REMOTE)

func test_golden_save_loads() -> void:
	var path := "res://tests/fixtures/golden_save_v%d.json" % SaveCodec.FORMAT_VERSION
	var txt := FileAccess.get_file_as_string(path)
	var r := SaveCodec.decode(txt)
	check(r.ok, r.error)
	eq(SaveState.missing_keys(r.data).size(), 0, "golden has every Pass 11 §5 field")
	eq(r.header.format_version, SaveCodec.FORMAT_VERSION)
	eq(SaveCodec.encode(r.header, r.data), txt, "format is byte-stable")

func test_golden_v1_remains_byte_stable_and_migrates() -> void:
	var txt := FileAccess.get_file_as_string("res://tests/fixtures/golden_save_v1.json")
	var r := SaveCodec.decode(txt)
	check(r.ok, r.error)
	eq(r.header.format_version, 1)
	eq(SaveCodec.encode(r.header, r.data), txt, "v1 fixture is not rewritten")
	var m := SaveMigrations.migrate({"header": r.header, "data": r.data})
	eq(int(m.header.format_version), 2)
	eq(String(m.data.facing), "down")
	eq(SaveState.missing_keys(m.data).size(), 0)

func test_migration_scaffold_covers_every_version() -> void:
	var st := SaveMigrations.steps()
	for v in range(1, SaveCodec.FORMAT_VERSION + 1):
		check(FileAccess.file_exists("res://tests/fixtures/golden_save_v%d.json" % v), "golden fixture v%d exists" % v)
		if v < SaveCodec.FORMAT_VERSION:
			check(st.has(v), "migration step from v%d" % v)
		var r := SaveCodec.decode(FileAccess.get_file_as_string("res://tests/fixtures/golden_save_v%d.json" % v))
		var m := SaveMigrations.migrate({"header": r.header, "data": r.data})
		eq(int(m.header.format_version), SaveCodec.FORMAT_VERSION, "v%d migrates to current" % v)
		eq(SaveState.missing_keys(m.data).size(), 0)
