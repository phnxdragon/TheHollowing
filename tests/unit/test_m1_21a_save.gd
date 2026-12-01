extends TestCase
## M1-21a: shrine slots, pre-boss checkpoint, wipe/WAKE, SG-21..SG-26, QC-042, QC-043.
## No suspend resume (SG-25: an existing suspend file is ignored). Uses a throwaway
## GameSave backend under user://test_tmp.

const ROOT := "user://test_tmp/m1_21a_save"

func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameSave")

func _install() -> void:
	_rm(ROOT)
	var gs := _gs()
	gs.backend = LocalSaveBackend.new(ROOT + "/saves", ROOT + "/local")
	gs.settings = SettingsStore.new(ROOT + "/local/settings.json").load_or_default()
	gs.state_provider = Callable()
	gs.live = {}

func _restore() -> void:
	var gs := _gs()
	gs.backend = LocalSaveBackend.new()
	gs.settings = SettingsStore.shared()
	gs.state_provider = Callable()
	gs.live = {}
	_rm(ROOT)

func _corrupt(id: String) -> void:
	var path := String(_gs().backend.path_of(id))
	var txt := FileAccess.get_file_as_string(path)
	var bad := txt.replace("sha256:", "sha256:dead")
	check(bad != txt, "tamper applied to " + id)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(bad)
	f.close()

func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)

func _session(map_id: String = "TAMAR_DEV") -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, map_id)
	return [world, s]

func _free(pair: Array) -> void:
	for n in [pair[1], pair[0]]:
		if n != null and is_instance_valid(n):
			n.free()

func _close_auto(s: PlaySession) -> void:
	if s.state == &"text" and s.text != null and s.text.model != null:
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})

func _key(s: PlaySession) -> String:
	if s.text == null or s.text.model == null:
		return ""
	return String(s.text.model.current().get("key", ""))

func r_ok(r: Dictionary) -> bool:
	check(r.get("ok", false), r.get("error", ""))
	return r.get("ok", false)

func _rewrite_future(id: String) -> void:
	var gs := _gs()
	var r: Dictionary = gs.read(id)
	check(r.get("ok", false), r.get("error", ""))
	var hdr: Dictionary = r.header.duplicate(true)
	hdr["format_version"] = 99
	eq(gs.backend.write(id, SaveCodec.encode(hdr, r.data)), OK)

func test_pre_boss_checkpoint_written_before_warden() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.party_hp = 10
	s.field_model.cell = Vector2i(9, 10)
	s.field_model.move_from = Vector2i(9, 11)
	s.field_model.facing = &"up"
	s._battle("WARDEN_FIGHT")
	var gs := _gs()
	check(gs.has_checkpoint(), "checkpoint is written from the game loop before the Warden")
	# Live HP is topped so the first try also starts at the floor (A-01).
	var floor_hp := PartyStats.hp_floor(s.party_max_hp, 60)
	check(s.party_hp >= floor_hp, "live HP topped to %d, got %d" % [floor_hp, s.party_hp])
	check(s.battle_model.party.hp >= floor_hp, "the fight itself starts at the floor")
	var r: Dictionary = gs.load_checkpoint()
	check(r.ok, r.get("error", ""))
	check(gs.has_checkpoint(), "checkpoint is not deleted on load")
	eq(int(r.data.party[0].hp), s.party_hp)
	check(int(r.data.party[0].hp) >= floor_hp)
	eq(int(r.data.position[0]), 8)
	eq(int(r.data.position[1]), 11, "WAKE spawn [8,11] (bible 9c8512f8)")
	eq(String(r.data.facing), "up")
	eq(String(r.data.map), "TAMAR_DEV")
	# Second load still works.
	eq(int(gs.load_checkpoint().data.party[0].hp), int(r.data.party[0].hp))
	_free(pair)
	_restore()

func test_warden_win_writes_checkpoint_with_ch1_warden_won() -> void:
	# SL 02:03 / 02:06 (bible eaca6645): a Warden win does not clear the snapshot
	# (CC-03 would). It sets ch1_warden_won on live, then writes the post-fight
	# checkpoint so the flag is in the file.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s._battle("WARDEN_FIGHT")
	var gs := _gs()
	check(gs.has_checkpoint())
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	check(gs.has_checkpoint(), "post-fight checkpoint is kept")
	var r: Dictionary = gs.load_checkpoint()
	check(r.ok, r.get("error", ""))
	eq(int(r.data.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1)
	eq(int(s.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1)
	_free(pair)
	_restore()

func test_wake_at_checkpoint_restores_topped_field() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.party_hp = 10
	s.field_model.cell = Vector2i(9, 10)
	s.field_model.move_from = Vector2i(9, 11)
	s._battle("WARDEN_FIGHT")
	# Simulate a wipe, then WAKE.
	s.party_hp = 0
	s.last_result = BattleModel.Result.LOSE
	s.result_choice = "SYS_WIPE_WAKE_AT_CHECKPOINT"
	s._return_from_battle()
	eq(s.state, &"field")
	eq(s.field_model.cell, Vector2i(8, 11), "WAKE at [8,11] facing up (bible 9c8512f8)")
	eq(String(s.field_model.facing), "up")
	check(s.party_hp >= PartyStats.hp_floor(s.party_max_hp, 60))
	check(_gs().has_checkpoint(), "wake does not consume the checkpoint")
	_free(pair)
	_restore()

func test_shrine_save_yes_writes_manual_slot() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.party_hp = 51
	s.geld = 40
	s.field_model.cell = Vector2i(7, 12)
	s.open_shrine_save()
	eq(s.state, &"text")
	eq(_key(s), "CH1_FIRST_SAVE_01")
	eq(s.text.model.full_text(), "A shrine. Rest here to\nkeep your journey.\nSave? YES / NO")
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	var r: Dictionary = gs.load_manual("slot_001")
	check(r.ok, r.get("error", ""))
	eq(int(r.data.party[0].hp), 51)
	eq(int(r.data.geld), 40)
	eq(String(r.data.map), "TAMAR_DEV")
	eq(int(r.data.position[1]), 12)
	eq(String(r.data.facing), String(s.field_model.facing))
	check(SaveBackend.is_synced("slot_001"), "shrine saves are the ones that sync")
	eq(_key(s), "SAVE_DONE_01")
	eq(s.text.model.full_text(), "Your journey is kept.")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(s.state, &"field")
	_free(pair)
	_restore()

func test_shrine_save_no_does_not_write() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.open_shrine_save()
	s.text.model.choice_cursor = 1
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(_gs().list_slots(), PackedStringArray([]))
	eq(s.state, &"field")
	_free(pair)
	_restore()

func test_shrine_trigger_kind_opens_the_prompt() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s._on_trigger({"id": "DEV_SHRINE", "kind": "shrine", "formation": "", "beats": [], "set_flag": "", "seen_flag": ""})
	eq(_key(s), "CH1_FIRST_SAVE_01")
	_free(pair)
	_restore()

func test_first_quit_hint_is_mobile_only() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.first_quit_hint_mobile = true
	s.open_shrine_save()
	# NO does not show the first-quit box (only a successful save does).
	s.text.model.choice_cursor = 1
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(s.state, &"field")
	s.open_shrine_save()
	eq(_key(s), "SAVE_PROMPT_01")
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(_key(s), "SAVE_DONE_01")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(_key(s), "CH1_FIRST_QUIT_01")
	eq(s.text.model.full_text(), "Quitting keeps one\nsuspend. It's gone once\nloaded. Shrines keep.")
	eq(int(_gs().settings.get_value(PlaySession.FIRST_QUIT_FLAG, 0)), 0, "flag is written when the box is dismissed")
	check(not s.event_flags.has(PlaySession.FIRST_QUIT_FLAG))
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(s.state, &"field")
	eq(int(_gs().settings.get_value(PlaySession.FIRST_QUIT_FLAG, 0)), 1)
	_free(pair)
	# A later launch still has the flag in settings, so YES does not show the box again.
	var pair2 := _session("TAMAR_DEV")
	var s2: PlaySession = pair2[1]
	s2.first_quit_hint_mobile = true
	s2.event_flags["ch1_first_save_seen"] = 1
	s2.open_shrine_save()
	s2.text.model.choice_cursor = 0
	s2.text.model._pick()
	s2._on_text_done(s2.text.model.choices)
	eq(_key(s2), "SAVE_DONE_01")
	s2.text.model.phase = TextBoxModel.Phase.DONE
	s2._on_text_done({})
	eq(s2.state, &"field")
	_free(pair2)
	_restore()

func test_later_shrine_visit_uses_save_prompt_and_writes_a_new_slot() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(_gs().list_slots(), PackedStringArray(["slot_001"]))
	s.open_shrine_save()
	eq(_key(s), "SAVE_PROMPT_01")
	eq(s.text.model.full_text(), "Save? YES / NO")
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(_gs().list_slots(), PackedStringArray(["slot_001", "slot_002"]), "YES writes a new slot, no overwrite")
	eq(int(_gs().read_header("slot_002").save_counter), 2)
	eq(String(_gs().newest_manual_slot()), "slot_002")
	eq(_key(s), "SAVE_DONE_01")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(s.state, &"field")
	_free(pair)
	_restore()

func test_failed_shrine_write_shows_save_fail_and_plays_error() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	var gs := _gs()
	s.audio_on = true
	gs.backend = _FailBackend.new(ROOT + "/saves", ROOT + "/local")
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(_key(s), "SAVE_FAIL_01")
	eq(s.text.model.full_text(), "The shrine is silent.\nNothing was kept.")
	var ga := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameAudio")
	if ga:
		eq(String(ga.last_sfx), "SFX_ERROR")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(s.state, &"field")
	eq(gs.list_slots(), PackedStringArray([]))
	_free(pair)
	_restore()


class _FailBackend extends LocalSaveBackend:
	func write(_id: String, _text: String) -> Error:
		return ERR_CANT_CREATE

func test_load_save_picks_newest_slot_by_counter() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.party_hp = 40
	s.field_model.cell = Vector2i(3, 5)
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	s.party_hp = 55
	s.field_model.cell = Vector2i(6, 8)
	s.field_model.facing = &"left"
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(String(_gs().newest_manual_slot()), "slot_002")
	s.party_hp = 10
	s.field_model.cell = Vector2i(9, 10)
	s._load_newest_shrine_save()
	eq(s.party_hp, 55)
	eq(s.field_model.cell, Vector2i(6, 8))
	eq(String(s.field_model.facing), "left")
	_free(pair)
	_restore()

func test_load_save_is_inert_without_a_shrine_save() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	check(not s._wipe_choice_enabled("SYS_WIPE_LOAD_SAVE"))
	s.result_choice = "SYS_WIPE_LOAD_SAVE"
	s.last_result = BattleModel.Result.LOSE
	# No battle view: apply the wipe choice helper path used after the result screen.
	s._load_newest_shrine_save()
	# With no slot it falls back to the field; it does not consume a checkpoint or crash.
	eq(s.state, &"field")
	eq(_gs().list_slots(), PackedStringArray([]))
	_free(pair)
	_restore()

func test_sg19_bad_checksums_are_not_silent() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	# A second, newer slot, then corrupt it: LOAD SAVE keeps the older valid one.
	s.party_hp = 11
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(String(gs.newest_manual_slot()), "slot_002")
	_corrupt("slot_002")
	eq(String(gs.newest_manual_slot()), "slot_001", "bad shrine slot is skipped")
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]), "bad shrine slot stays on disk")
	# All shrine slots bad: LOAD SAVE greys.
	_corrupt("slot_001")
	eq(String(gs.newest_manual_slot()), "")
	check(not s._wipe_choice_enabled("SYS_WIPE_LOAD_SAVE"))
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	# Bad checkpoint is discarded and WAKE greys.
	s.party_hp = 20
	s._write_pre_boss_checkpoint("WARDEN")
	check(gs.has_checkpoint())
	_corrupt("checkpoint")
	check(not gs.has_checkpoint(), "bad checkpoint is discarded")
	check(not gs.backend.exists("checkpoint"))
	check(not s._wipe_choice_enabled("SYS_WIPE_WAKE_AT_CHECKPOINT"))
	_free(pair)
	_restore()

func test_sg20_v1_loads_facing_down() -> void:
	_install()
	var txt := FileAccess.get_file_as_string("res://tests/fixtures/golden_save_v1.json")
	var decoded: Dictionary = SaveCodec.decode(txt)
	check(decoded.ok, decoded.get("error", ""))
	eq(int(decoded.header.format_version), 1)
	check(not decoded.data.has("facing") or String(decoded.data.get("facing", "")) == "")
	var m: Dictionary = SaveMigrations.migrate({"header": decoded.header, "data": decoded.data})
	eq(int(m.header.format_version), 2)
	eq(String(m.data.facing), "down")
	_restore()

func test_sg20_future_slot_is_kept_and_skipped() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	s.party_hp = 11
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	eq(String(gs.newest_manual_slot()), "slot_002")
	_rewrite_future("slot_002")
	eq(String(gs.read("slot_002").get("error", "")), "future format")
	eq(String(gs.newest_manual_slot()), "slot_001", "newer-format slot is skipped")
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]), "and stays on disk")
	_rewrite_future("slot_001")
	eq(String(gs.newest_manual_slot()), "")
	check(not s._wipe_choice_enabled("SYS_WIPE_LOAD_SAVE"))
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	_free(pair)
	_restore()

func test_sg20_future_checkpoint_greys_wake_and_stays() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.party_hp = 20
	s._write_pre_boss_checkpoint("WARDEN")
	check(_gs().has_checkpoint())
	_rewrite_future("checkpoint")
	eq(String(_gs().read("checkpoint").get("error", "")), "future format")
	check(not _gs().has_checkpoint(), "WAKE is greyed")
	check(_gs().backend.exists("checkpoint"), "file stays until the next checkpoint write")
	check(not s._wipe_choice_enabled("SYS_WIPE_WAKE_AT_CHECKPOINT"))
	var r: Dictionary = _gs().load_checkpoint()
	check(not r.ok)
	check(_gs().backend.exists("checkpoint"), "load does not discard it")
	s.party_hp = 22
	s._write_pre_boss_checkpoint("WARDEN")
	check(_gs().has_checkpoint())
	var r2: Dictionary = _gs().load_checkpoint()
	check(r2.ok, r2.get("error", ""))
	eq(int(r2.header.format_version), SaveCodec.FORMAT_VERSION)
	_free(pair)
	_restore()


## Comparable snapshot: every save-body field except playtime_frames (the clock
## keeps ticking) and _rng (int64s are not bit-stable through JSON floats).




func _cold_boot() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "")
	return [world, s]

func _rewrite_body(id: String, data: Dictionary) -> void:
	var gs := _gs()
	var r: Dictionary = gs.read(id)
	check(r.get("ok", false), r.get("error", ""))
	eq(gs.backend.write(id, SaveCodec.encode(r.header, data)), OK)

func _save_shrine(s: PlaySession) -> void:
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	if s.state == &"text":
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})
	if s.state == &"text":
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})

## TG-06: nanosecond mtime so a same-bytes rewrite in the same second is caught.
func _file_mtime(path: String) -> String:
	var abs := ProjectSettings.globalize_path(path)
	var out: Array = []
	if OS.execute("stat", PackedStringArray(["-c", "%.9Y", abs]), out, true) == 0 and not out.is_empty():
		var s := String(out[0]).strip_edges()
		if s != "":
			return s
	return str(FileAccess.get_modified_time(path))

func _device_file_bytes() -> Dictionary:
	var out := {}
	_collect_file_bytes(ROOT, "", out)
	return out

func _collect_file_bytes(dir: String, rel: String, out: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		var path := dir.path_join(f)
		var key := rel.path_join(f) if rel != "" else f
		out[key] = {
			"bytes": FileAccess.get_file_as_bytes(path),
			"mtime": _file_mtime(path),
		}
	for d in DirAccess.get_directories_at(dir):
		var sub := rel.path_join(d) if rel != "" else d
		_collect_file_bytes(dir.path_join(d), sub, out)

func _assert_device_files_identical(before: Dictionary, after: Dictionary, why: String) -> void:
	var bk: Array = before.keys()
	bk.sort()
	var ak: Array = after.keys()
	ak.sort()
	eq(ak, bk, "%s: same files on disk" % why)
	for k in bk:
		var a: Dictionary = after[k]
		var b: Dictionary = before[k]
		eq((a["bytes"] as PackedByteArray).hex_encode(), (b["bytes"] as PackedByteArray).hex_encode(), "%s: %s is byte-identical" % [why, k])
		eq(String(a.get("mtime", "")), String(b.get("mtime", "")), "%s: %s mtime unchanged" % [why, k])

func _plant_suspend(gs: Node) -> String:
	var body := SaveState.empty()
	body["hero_name"] = "TAMAR"
	body["map"] = "TAMAR_DEV"
	body["position"] = [7, 12]
	body["facing"] = "up"
	body["chapter"] = 1
	body["geld"] = 1
	body["party"] = [{
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 69, "mp_charges": [2],
	}]
	var hdr := SaveCodec.make_header("suspend", body, 1, "dev", 0)
	eq(gs.backend.write("suspend", SaveCodec.encode(hdr, body)), OK)
	return String(gs.backend.path_of("suspend"))

func test_sg21_return_to_title_when_both_greyed() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	eq(_gs().list_slots(), PackedStringArray([]))
	check(not _gs().has_checkpoint())
	s._skip_pre_boss_checkpoint = true
	s._battle("WARDEN_FIGHT")
	check(not _gs().has_checkpoint())
	check(not s._wipe_choice_enabled(PlaySession.WIPE_WAKE))
	check(not s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	s._on_battle_done(BattleModel.Result.LOSE)
	var keys := s._wipe_menu_keys()
	eq(keys, PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD, PlaySession.WIPE_TITLE]))
	eq(s.battle_view.result_menu.size(), 3, "the soft-lock test passes only if row 3 appears")
	eq(s.battle_view.result_menu[2], "RETURN TO TITLE")
	eq(s.battle_view.result_cursor, 2, "row 3 is highlighted by default")
	eq(s.battle_view.result_menu_enabled, [false, false, true])
	check(s._wipe_choice_enabled(PlaySession.WIPE_TITLE), "row 3 is live")
	var row: Dictionary = DataTables.row(PlaySession.WIPE_STRINGS, PlaySession.WIPE_TITLE)
	eq(String(row.text), "RETURN TO TITLE")
	eq(String(row.speaker), "SYSTEM")
	eq(String(row.border), "white")
	eq(String(row.status), "BIBLE")
	eq(String(row.source), "bible 5abca4c2 SG-23 L3880")
	var before := _device_file_bytes()
	s.result_choice = PlaySession.WIPE_TITLE
	s._return_from_battle()
	check(s.naming_model != null, "RETURN TO TITLE leaves the wipe and starts a new boot")
	eq(_key(s), "CH1_NAMING_01")
	_assert_device_files_identical(before, _device_file_bytes(), "SG-23 no-slot boot")
	eq(_gs().list_slots(), PackedStringArray([]))
	_free(pair)
	_restore()

## SG-23: the row uses the final bible text, and picking it leaves every device
## file byte-identical (kept-unreadable slot and future checkpoint included).
func test_sg23_return_to_title_text_and_files_untouched() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	if s.state == &"text":
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})
	if s.state == &"text":
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})
	s._write_pre_boss_checkpoint("WARDEN")
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	check(gs.has_checkpoint())
	_corrupt("slot_001")
	_rewrite_future("checkpoint")
	check(not s._wipe_choice_enabled(PlaySession.WIPE_WAKE))
	check(not s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	eq(gs.list_slots(), PackedStringArray(["slot_001"]), "unreadable slot stays on disk")
	check(gs.backend.exists("checkpoint"), "future checkpoint stays on disk")
	s._skip_pre_boss_checkpoint = true
	s._battle("WARDEN_FIGHT")
	s._on_battle_done(BattleModel.Result.LOSE)
	eq(s.battle_view.result_menu[2], "RETURN TO TITLE")
	eq(s.battle_view.result_cursor, 2)
	var before := _device_file_bytes()
	check(not before.is_empty(), "device files exist to compare")
	s.result_choice = PlaySession.WIPE_TITLE
	s._return_from_battle()
	eq(_key(s), "CH1_NAMING_01", "no valid slot: normal boot ends at naming")
	_assert_device_files_identical(before, _device_file_bytes(), "SG-23 after RETURN TO TITLE")
	_free(pair)
	_restore()

## SG-21: with a valid slot, row 3 does not appear. Direct RETURN TO TITLE
## still follows SG-26 and reloads that slot at the shrine; files stay byte-identical.
func test_sg26_return_to_title_with_valid_slot_reloads_it() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	s.geld = 333
	_save_shrine(s)
	s._write_pre_boss_checkpoint("WARDEN")
	var gs := _gs()
	eq(String(gs.newest_manual_slot()), "slot_001")
	check(gs.has_checkpoint())
	check(s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	eq(s._wipe_menu_keys(), PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD]))
	_plant_suspend(gs)
	var before := _device_file_bytes()
	s._return_to_title()
	eq(s.state, &"field", "SG-26: a valid slot is reloaded, not naming")
	eq(String(s.field_model.map.id), "TAMAR_DEV")
	eq(s.field_model.cell, Vector2i(7, 12))
	eq(String(s.field_model.facing), "up")
	eq(s.geld, 333)
	check(s.text == null or s.text.model == null or not s.text.model.active(), "no picker or box")
	_assert_device_files_identical(before, _device_file_bytes(), "SG-26 valid-slot files and suspend untouched")
	eq(String(gs.newest_manual_slot()), "slot_001")
	check(gs.has_checkpoint())
	_free(pair)
	_restore()

func test_sg22_shrine_and_checkpoint_rng_continues() -> void:
	_install()
	const N := 32
	# --- shrine slot ---
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	for i in 17:
		s.rng.next_u32()
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	var gs := _gs()
	var slot := String(gs.newest_manual_slot())
	check(slot != "")
	var saved: Dictionary = gs.load_manual(slot)
	check(saved.ok, saved.get("error", ""))
	check(saved.data.has("_rng"), "shrine slot stores RNG (SG-22)")
	eq((saved.data["_rng"] as Array).size(), 4, "RNG is four uint32 parts")
	var control := Pcg32.new()
	control.import_parts(saved.data["_rng"])
	var expected: Array = []
	for i in N:
		expected.append(control.next_u32())
	var live: Array = []
	for i in N:
		live.append(s.rng.next_u32())
	eq(live, expected, "uninterrupted shrine stream matches the saved generator")
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})
	if s.state == &"text":
		s.text.model.phase = TextBoxModel.Phase.DONE
		s._on_text_done({})
	_free(pair)
	var pair2 := _session("TAMAR_DEV")
	var s2: PlaySession = pair2[1]
	s2._load_newest_shrine_save()
	var got: Array = []
	for i in N:
		got.append(s2.rng.next_u32())
	eq(got, expected, "loaded shrine slot continues the exact stream")
	_free(pair2)
	# --- checkpoint ---
	var pair3 := _session("TAMAR_DEV")
	var s3: PlaySession = pair3[1]
	for i in 9:
		s3.rng.next_u32()
	s3._write_pre_boss_checkpoint("WARDEN")
	var ck: Dictionary = gs.load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	check(ck.data.has("_rng"), "checkpoint stores RNG (SG-22)")
	eq((ck.data["_rng"] as Array).size(), 4)
	var control2 := Pcg32.new()
	control2.import_parts(ck.data["_rng"])
	var expected2: Array = []
	for i in N:
		expected2.append(control2.next_u32())
	var live2: Array = []
	for i in N:
		live2.append(s3.rng.next_u32())
	eq(live2, expected2, "uninterrupted checkpoint stream matches the saved generator")
	_free(pair3)
	var pair4 := _session("TAMAR_DEV")
	var s4: PlaySession = pair4[1]
	s4._wake_at_checkpoint()
	var got2: Array = []
	for i in N:
		got2.append(s4.rng.next_u32())
	eq(got2, expected2, "loaded checkpoint continues the exact stream")
	_free(pair4)
	_restore()

func test_sg22_rng_parts_survive_json() -> void:
	# Bit 63 set: a raw int64 would not survive JSON float rounding.
	var rng := Pcg32.new()
	rng._state = (1 << 63) | 0x0123456789ABCDEF
	rng._inc = (1 << 60) | 0x1111111122222222 | 1
	var body := {"hero_name": "EDRIC", "map": "TAMAR_DEV", "_rng": rng.export_parts()}
	# pad required keys so encode/decode of just _rng is enough here
	var txt := SaveCodec.encode(SaveCodec.make_header("manual", body, 1, "dev", 0), body)
	var r := SaveCodec.decode(txt)
	check(r.ok, r.get("error", ""))
	var loaded := Pcg32.new()
	loaded.import_parts(r.data["_rng"])
	eq(loaded.get_state(), rng.get_state())
	for i in 16:
		eq(loaded.next_u32(), rng.next_u32(), "draw %d" % i)

## QC-042: a slot at (500,-7) is a bad slot under SG-19 (kept, skipped). LOAD SAVE
## falls through to the newest valid slot.
func test_qc042_off_map_slot_skipped_falls_to_older() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	_save_shrine(s)
	s.field_model.cell = Vector2i(8, 13)
	_save_shrine(s)
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	eq(String(gs.newest_manual_slot()), "slot_002")
	var r2: Dictionary = gs.read("slot_002")
	check(r2.ok, r2.get("error", ""))
	var body: Dictionary = r2.data.duplicate(true)
	body["position"] = [500, -7]
	eq(gs.backend.write("slot_002", SaveCodec.encode(r2.header, body)), OK)
	var bad: Dictionary = gs.read("slot_002")
	check(not bad.ok, "off-map slot fails validation")
	eq(String(bad.get("error", "")), "off map")
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]), "bad slot stays on disk")
	eq(String(gs.newest_manual_slot()), "slot_001", "LOAD SAVE falls to the older valid slot")
	s._load_newest_shrine_save()
	eq(s.field_model.cell, Vector2i(7, 12), "the older valid slot is the one applied")
	_free(pair)
	_restore()

## QC-042: an unknown bag item id fails validation and is skipped (kept on disk).
func test_qc042_unknown_item_slot_fails() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body["items"] = [["NO_SUCH_ITEM", 1]]
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var bad: Dictionary = gs.read("slot_001")
	check(not bad.ok)
	eq(String(bad.get("error", "")), "unknown item")
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	eq(String(gs.newest_manual_slot()), "", "no valid slot remains")
	check(not s._wipe_choice_enabled(PlaySession.WIPE_LOAD), "LOAD SAVE is greyed")
	_free(pair)
	_restore()

## QC-042 / SG-28: HP above max or below 0 fails. A single-member 0/max
## party is also invalid (every member at HP 0).
func test_qc042_bad_hp_slot_fails() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var mx := PartyStats.max_hp(r.data.party[0])
	for hp in [0, mx + 1, -1]:
		var body: Dictionary = r.data.duplicate(true)
		body.party[0].hp = hp
		body.party[0].erase("ko")
		eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
		var bad: Dictionary = gs.read("slot_001")
		check(not bad.ok, "hp %d must fail" % hp)
		eq(String(bad.get("error", "")), "bad hp")
	eq(gs.list_slots(), PackedStringArray(["slot_001"]), "bad slot stays on disk")
	eq(String(gs.newest_manual_slot()), "")
	_free(pair)
	_restore()

## SG-28: a single-member 0/69 slot is a bad file under SG-19: kept and skipped.
func test_sg28_single_member_hp0_slot_kept_and_skipped() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	eq(PartyStats.max_hp(r.data.party[0]), 69)
	var body: Dictionary = r.data.duplicate(true)
	body.party[0].hp = 0
	body.party[0].erase("ko")
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var bad: Dictionary = gs.read("slot_001")
	check(not bad.ok)
	eq(String(bad.get("error", "")), "bad hp")
	eq(gs.list_slots(), PackedStringArray(["slot_001"]), "slot is kept")
	eq(String(gs.newest_manual_slot()), "", "all-HP-0 slot is skipped")
	check(not s._wipe_choice_enabled(PlaySession.WIPE_LOAD), "LOAD SAVE is greyed")
	_free(pair)
	_restore()

## SG-28: a mixed party (one member at HP 0, one at HP >= 1) is valid, and
## the KO'd member loads still KO'd.
func test_sg28_mixed_party_loads_ko_kept() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	s.geld = 333
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	var edric: Dictionary = body.party[0].duplicate(true)
	edric["hp"] = 51
	edric.erase("ko")
	var nell := {
		"id": "NELL", "level": 3, "xp": 75, "hp": 0, "mp_charges": [2],
	}
	body["party"] = [edric, nell]
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var ok: Dictionary = gs.read("slot_001")
	check(ok.ok, ok.get("error", "mixed party must be valid"))
	eq(String(gs.newest_manual_slot()), "slot_001")
	s._load_newest_shrine_save()
	eq(s.party_hp, 51)
	eq(s.geld, 333)
	var live: Array = gs.live.get("party", [])
	eq(live.size(), 2, "both members are kept")
	eq(int(live[0].hp), 51)
	eq(int(live[1].hp), 0, "KO'd member stays at HP 0")
	eq(String(live[1].id), "NELL")
	_free(pair)
	_restore()

## QC-042: a checkpoint that fails validation is discarded and WAKE is greyed.
func test_qc042_bad_checkpoint_greys_wake() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s._write_pre_boss_checkpoint("WARDEN")
	var gs := _gs()
	check(gs.has_checkpoint())
	var r: Dictionary = gs.read("checkpoint")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body["position"] = [500, -7]
	eq(gs.backend.write("checkpoint", SaveCodec.encode(r.header, body)), OK)
	# has_checkpoint / load_checkpoint discard a failed (non-future) checkpoint (SG-19).
	check(not gs.has_checkpoint(), "WAKE is greyed")
	check(not gs.backend.exists("checkpoint"), "failed checkpoint is discarded")
	check(not s._wipe_choice_enabled(PlaySession.WIPE_WAKE))
	_free(pair)
	_restore()

## QC-043: on touch, the game-over sidebar shows the wipe rows, not battle commands.
## Tapping the live row 3 runs RETURN TO TITLE.
func test_qc043_touch_game_over_sidebar_is_wipe_rows() -> void:
	_install()
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var touch := TouchLayer.new()
	tree.root.add_child(touch)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, touch, 7, "TAMAR_DEV")
	s._skip_pre_boss_checkpoint = true
	s._battle("WARDEN_FIGHT")
	s._on_battle_done(BattleModel.Result.LOSE)
	s.battle_view._done = true
	eq(s.battle_view.result_menu, PackedStringArray(["WAKE AT CHECKPOINT", "LOAD SAVE", "RETURN TO TITLE"]))
	eq(s.battle_view.result_cursor, 2)
	eq(s.battle_view.result_menu_enabled, [false, false, true])
	s.battle_view.result_menu_visible = true
	touch.set_mode(TouchLayer.Mode.MENU)
	touch.set_items(s.battle_view.result_menu, s.battle_view.result_cursor)
	# The per-frame edric tick (battle_view.gd, the QC-043 cause) used to redraw CALL here.
	s.battle_view._tick_edric()
	s.battle_view._sync_touch()
	eq(touch.labels, PackedStringArray(["WAKE AT CHECKPOINT", "LOAD SAVE", "RETURN TO TITLE"]))
	eq(touch.column.highlighted, 2)
	check(not ("CALL" in touch.labels), "battle commands must not own the sidebar")
	# Row 3 is already highlighted; activating it (the second-tap confirm) runs the row.
	eq(String(s._wipe_menu_keys()[s.battle_view.result_cursor]), PlaySession.WIPE_TITLE)
	s.result_choice = PlaySession.WIPE_TITLE
	s._return_from_battle()
	eq(_key(s), "CH1_NAMING_01")
	if s.has_method("_unbind_naming_touch"):
		s._unbind_naming_touch()
	s.free()
	world.free()
	touch.free()
	_restore()

## SG-24: RETURN TO TITLE starts a fresh session. Playtime is 0, the RNG is
## re-seeded, in-memory run state is discarded, and device files stay byte-identical.
func test_sg24_return_to_title_is_a_fresh_session() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	# A kept-invalid file so there is something on disk, but no *valid* slot
	# (SG-21: this is when RETURN TO TITLE appears; boot order ends at naming).
	_save_shrine(s)
	_corrupt("slot_001")
	s.geld = 123
	s.event_flags["ch1_first_save_seen"] = 1
	s.party_hp = 10
	for i in 11:
		s.rng.next_u32()
	var old_rng: Array = s.rng.export_parts()
	var clock: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameClock")
	clock.frame = 1153
	var before := _device_file_bytes()
	var start_geld := DataTables.int_of("res://data/stats/start.csv", "START_GELD")
	s._return_to_title()
	eq(int(clock.frame), 0, "playtime resets to 0")
	eq(_key(s), "CH1_NAMING_01")
	var after_state := s.capture_state()
	eq(int(after_state.get("playtime_frames", -1)), 0)
	check(s.rng.export_parts() != old_rng, "RNG is re-seeded as a new run")
	eq(s.geld, start_geld)
	eq(s.party_hp, s.party_max_hp)
	eq(s.event_flags, {})
	_assert_device_files_identical(before, _device_file_bytes(), "SG-24 files untouched")
	_free(pair)
	_restore()

## SG-25 (M1-21a only): an existing suspend file is ignored. No resume, no box,
## no delete, and the file stays byte-identical.
func test_sg25_existing_suspend_is_ignored() -> void:
	_install()
	var gs := _gs()
	var body := SaveState.empty()
	body["hero_name"] = "TAMAR"
	body["map"] = "TAMAR_DEV"
	body["position"] = [7, 12]
	body["chapter"] = 1
	body["party"] = [{
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 69, "mp_charges": [2],
	}]
	var hdr := SaveCodec.make_header("suspend", body, 1, "dev", 0)
	eq(gs.backend.write("suspend", SaveCodec.encode(hdr, body)), OK)
	var path := String(gs.backend.path_of("suspend"))
	var before := FileAccess.get_file_as_bytes(path)
	var before_mtime := _file_mtime(path)
	check(not before.is_empty())
	# Boot path (no map): naming, no SUSPEND_FAIL_01.
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "")
	eq(_key(s), "CH1_NAMING_01", "boot does not show SUSPEND_FAIL_01")
	check(s.field_model == null, "a leftover suspend is not resumed")
	eq(s.party_hp, s.party_max_hp)
	check(gs.backend.exists("suspend"))
	eq(FileAccess.get_file_as_bytes(path).hex_encode(), before.hex_encode(), "suspend stays byte-identical")
	eq(_file_mtime(path), before_mtime, "suspend mtime unchanged")
	s.free()
	world.free()
	# A field start also leaves it untouched.
	var pair := _session("TAMAR_DEV")
	eq(FileAccess.get_file_as_bytes(path).hex_encode(), before.hex_encode())
	eq(_file_mtime(path), before_mtime, "suspend mtime unchanged after field start")
	check(_key(pair[1]) != "SUSPEND_FAIL_01")
	_free(pair)
	_restore()

## SG-26: a cold boot with a valid shrine slot loads it at the shrine (state,
## facing, RNG stream), with no picker and no box.
func test_sg26_cold_boot_loads_newest_valid_slot_at_shrine() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	s.geld = 333
	s.party_hp = 51
	for i in 13:
		s.rng.next_u32()
	_save_shrine(s)
	var gs := _gs()
	var saved: Dictionary = gs.load_manual("slot_001")
	check(saved.ok, saved.get("error", ""))
	var control := Pcg32.new()
	control.import_parts(saved.data["_rng"])
	var expected: Array = []
	for i in 32:
		expected.append(control.next_u32())
	var facing := String(saved.data.get("facing", ""))
	eq(facing, "up")
	eq(int(saved.data.get("geld", 0)), 333)
	_plant_suspend(gs)
	_free(pair)
	var before := _device_file_bytes()
	var pair2 := _cold_boot()
	var s2: PlaySession = pair2[1]
	eq(s2.state, &"field")
	eq(String(s2.field_model.map.id), "TAMAR_DEV")
	eq(s2.field_model.cell, Vector2i(7, 12))
	eq(String(s2.field_model.facing), "up")
	eq(s2.geld, 333)
	eq(s2.party_hp, 51)
	check(s2.text == null or s2.text.model == null or not s2.text.model.active(), "no picker or box")
	var got: Array = []
	for i in 32:
		got.append(s2.rng.next_u32())
	eq(got, expected, "cold boot continues the saved RNG stream")
	_assert_device_files_identical(before, _device_file_bytes(), "SG-26 leftover suspend and slots untouched")
	_free(pair2)
	_restore()

## SG-26: with only bad or v99 slots, a cold boot goes to naming and every
## device file stays byte-identical.
func test_sg26_cold_boot_bad_or_v99_slots_name_and_files_stay() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	s.field_model.cell = Vector2i(8, 13)
	_save_shrine(s)
	_corrupt("slot_001")
	_rewrite_future("slot_002")
	eq(String(_gs().newest_manual_slot()), "")
	eq(_gs().list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	_free(pair)
	var before := _device_file_bytes()
	var pair2 := _cold_boot()
	eq(_key(pair2[1]), "CH1_NAMING_01")
	check(pair2[1].field_model == null)
	_assert_device_files_identical(before, _device_file_bytes(), "SG-26 bad/v99 files untouched")
	eq(_gs().list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	_free(pair2)
	_restore()

## SG-26: with no slots, a cold boot goes to naming.
func test_sg26_cold_boot_no_slots_goes_to_naming() -> void:
	_install()
	eq(_gs().list_slots(), PackedStringArray([]))
	var pair := _cold_boot()
	eq(_key(pair[1]), "CH1_NAMING_01")
	check(pair[1].field_model == null)
	_free(pair)
	_restore()

## SG-26 / SG-21: RETURN TO TITLE, when no valid slot exists, still ends at naming.
func test_sg26_return_to_title_names_when_no_valid_slot() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s._skip_pre_boss_checkpoint = true
	s._battle("WARDEN_FIGHT")
	s._on_battle_done(BattleModel.Result.LOSE)
	s.result_choice = PlaySession.WIPE_TITLE
	s._return_from_battle()
	eq(_key(s), "CH1_NAMING_01")
	check(s.field_model == null)
	_free(pair)
	_restore()


## SG-27: in test mode the fixed seed carries into a RETURN TO TITLE run.
func test_sg27_test_mode_seed_carries_on_return_to_title() -> void:
	_install()
	var tree := Engine.get_main_loop() as SceneTree
	var gr: Node = tree.root.get_node_or_null("/root/GameRng")
	var old_fixed := bool(gr.fixed_seed)
	var old_seed := int(gr.seed_value)
	gr.fixed_seed = true
	gr.new_run(4242)
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	# No valid slot, so boot order ends at naming and the reseed is visible.
	_save_shrine(s)
	_corrupt("slot_001")
	for i in 9:
		s.rng.next_u32()
	s._return_to_title()
	eq(_key(s), "CH1_NAMING_01")
	eq(int(gr.seed_value), 4242, "fixed test seed is kept")
	check(bool(gr.fixed_seed))
	var control := Pcg32.new()
	control.seed_with(4242, 0x46_50)
	eq(s.rng.export_parts(), control.export_parts(), "session stream starts from the fixed seed")
	gr.fixed_seed = old_fixed
	gr.new_run(old_seed)
	_free(pair)
	_restore()

## SG-27: outside test mode, RETURN TO TITLE takes a fresh seed.
func test_sg27_outside_test_mode_seed_is_fresh() -> void:
	_install()
	var tree := Engine.get_main_loop() as SceneTree
	var gr: Node = tree.root.get_node_or_null("/root/GameRng")
	var old_fixed := bool(gr.fixed_seed)
	var old_seed := int(gr.seed_value)
	gr.fixed_seed = false
	gr.new_run(1111)
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	_corrupt("slot_001")
	s._return_to_title()
	eq(_key(s), "CH1_NAMING_01")
	check(int(gr.seed_value) != 1111, "outside test mode the seed is fresh")
	check(not bool(gr.fixed_seed))
	var control := Pcg32.new()
	control.seed_with(1111, 0x46_50)
	check(s.rng.export_parts() != control.export_parts(), "session stream is not the old seed")
	gr.fixed_seed = old_fixed
	gr.new_run(old_seed)
	_free(pair)
	_restore()

## QC-046: every load path restores playtime. A slot saved at 1790 frames,
## loaded, then re-saved 120 frames later records 1910 (L3890).
func test_qc046_shrine_load_and_resave_keeps_playtime() -> void:
	_install()
	var clock: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameClock")
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	clock.frame = 1790
	_save_shrine(s)
	var gs := _gs()
	var saved: Dictionary = gs.load_manual("slot_001")
	check(saved.ok, saved.get("error", ""))
	eq(int(saved.data.get("playtime_frames", -1)), 1790)
	eq(int(saved.header.get("playtime_frames", -1)), 1790)
	_free(pair)
	clock.frame = 3
	var pair2 := _cold_boot()
	var s2: PlaySession = pair2[1]
	eq(s2.state, &"field")
	eq(int(clock.frame), 1790, "SG-26 boot restores the slot playtime")
	clock.frame = 1910
	_save_shrine(s2)
	var again: Dictionary = gs.load_manual("slot_002")
	check(again.ok, again.get("error", ""))
	eq(int(again.data.get("playtime_frames", -1)), 1910, "resave 120 frames later records 1910")
	eq(int(again.header.get("playtime_frames", -1)), 1910)
	_free(pair2)
	_restore()

func test_qc046_checkpoint_wake_restores_playtime() -> void:
	_install()
	var clock: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameClock")
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	clock.frame = 1790
	s._write_pre_boss_checkpoint("WARDEN")
	var gs := _gs()
	var ck: Dictionary = gs.load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	eq(int(ck.data.get("playtime_frames", -1)), 1790)
	clock.frame = 12
	s._wake_at_checkpoint()
	eq(int(clock.frame), 1790, "WAKE restores checkpoint playtime")
	clock.frame = 1910
	s._write_pre_boss_checkpoint("WARDEN")
	var ck2: Dictionary = gs.load_checkpoint()
	eq(int(ck2.data.get("playtime_frames", -1)), 1910)
	_free(pair)
	_restore()

func test_qc046_return_to_title_playtime_zero_unless_slot_loads() -> void:
	_install()
	var clock: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameClock")
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	_corrupt("slot_001")
	clock.frame = 1790
	s._return_to_title()
	eq(_key(s), "CH1_NAMING_01")
	eq(int(clock.frame), 0, "SG-24: no valid slot, playtime stays 0")
	# A valid slot after RETURN TO TITLE takes that slot's playtime, not 0.
	var pair2 := _session("TAMAR_DEV")
	var s2: PlaySession = pair2[1]
	s2.field_model.cell = Vector2i(7, 12)
	clock.frame = 1790
	_save_shrine(s2)
	clock.frame = 50
	s2._return_to_title()
	eq(s2.state, &"field")
	eq(int(clock.frame), 1790, "SG-24 then SG-26: loaded slot restores its playtime")
	_free(pair2)
	_free(pair)
	_restore()

## QC-047 / SG-29: a valid file with EDRIC at HP 0 and NELL at 20 loads both,
## NELL alive. The next shrine save passes SG-28 and a relaunch loads it,
## not the older slot.
func test_qc047_full_party_roundtrip_and_relaunch() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	s.geld = 80
	_save_shrine(s)
	s.geld = 333
	_save_shrine(s)
	var gs := _gs()
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002"]))
	var r: Dictionary = gs.read("slot_002")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	var edric: Dictionary = body.party[0].duplicate(true)
	edric["hp"] = 0
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]}
	body["party"] = [edric, nell]
	body["guest"] = {}
	eq(gs.backend.write("slot_002", SaveCodec.encode(r.header, body)), OK)
	s._load_newest_shrine_save()
	eq(s.party_hp, 0)
	eq(s.geld, 333)
	var live: Array = gs.live.get("party", [])
	eq(live.size(), 2)
	eq(String(live[0].id), "EDRIC")
	eq(int(live[0].hp), 0)
	eq(String(live[1].id), "NELL")
	eq(int(live[1].hp), 20, "NELL loads alive")
	_save_shrine(s)
	eq(gs.list_slots(), PackedStringArray(["slot_001", "slot_002", "slot_003"]))
	var written: Dictionary = gs.read("slot_003")
	check(written.ok, written.get("error", "next shrine save must pass SG-28"))
	eq(SaveState.validation_error(written.data), "")
	eq(written.data.party.size(), 2)
	eq(int(written.data.party[0].hp), 0)
	eq(int(written.data.party[1].hp), 20)
	eq(String(gs.newest_manual_slot()), "slot_003")
	# The older slot is still the living solo Edric at 80 geld.
	var older: Dictionary = gs.read("slot_001")
	check(older.ok)
	eq(older.data.party.size(), 1)
	eq(int(older.data.get("geld", 0)), 80)
	_free(pair)
	var pair2 := _cold_boot()
	var s2: PlaySession = pair2[1]
	eq(s2.state, &"field")
	eq(s2.geld, 333, "relaunch loads the new mixed slot, not the older one")
	eq(s2.party_hp, 0)
	var live2: Array = gs.live.get("party", [])
	eq(live2.size(), 2)
	eq(int(live2[1].hp), 20)
	eq(String(live2[1].id), "NELL")
	_free(pair2)
	_restore()

## SG-29: the guest slot is saved and loaded, in order, including when empty.
func test_sg29_guest_slot_roundtrips() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	check(r.data.has("guest"), "new saves always write the guest slot")
	eq(r.data.guest, {})
	var body: Dictionary = r.data.duplicate(true)
	var sefa_lv := 3
	var sefa_hp := PartyStats.stat("SEFA", sefa_lv, "hp")
	body["guest"] = {"id": "SEFA", "level": sefa_lv, "xp": 0, "hp": sefa_hp, "mp_charges": [2]}
	body.party[0].hp = 51
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	check(gs.read("slot_001").ok, "living party + guest is valid")
	s._load_newest_shrine_save()
	eq(s.party_hp, 51)
	var g: Dictionary = gs.live.get("guest", {})
	eq(String(g.get("id", "")), "SEFA")
	eq(int(g.get("hp", -1)), sefa_hp)
	_save_shrine(s)
	var again: Dictionary = gs.read("slot_002")
	check(again.ok, again.get("error", ""))
	eq(String(again.data.guest.get("id", "")), "SEFA")
	eq(int(again.data.guest.get("hp", -1)), sefa_hp)
	eq(again.data.party.size(), 1)
	eq(int(again.data.party[0].hp), 51)
	_free(pair)
	_restore()

## SG-28 / SG-29: no save path writes a file our own validation rejects,
## including a member KO'd at save time and a mixed KO party.
func test_sg28_no_save_path_writes_an_invalid_file() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	var gs := _gs()
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]}
	var sefa := {"id": "SEFA", "level": 3, "xp": 0, "hp": PartyStats.stat("SEFA", 3, "hp"), "mp_charges": [2]}
	# Mixed party, lead KO'd, empty guest.
	s.party_hp = 0
	gs.live["party"] = [{
		"id": "EDRIC", "level": s.party_level, "xp": s.party_xp, "hp": 0,
		"mp_charges": s.mp_charges.duplicate(),
	}, nell.duplicate()]
	gs.live["guest"] = {}
	_save_shrine(s)
	_assert_written_valid(gs, "slot_001", "shrine mixed KO")
	s._write_pre_boss_checkpoint("WARDEN")
	_assert_written_valid(gs, "checkpoint", "checkpoint mixed KO")
	gs.state_provider = func(): return s.capture_state()
	eq(gs.write_suspend(), OK)
	_assert_written_valid(gs, "suspend", "suspend mixed KO")
	# Living lead + guest is valid and must still write.
	gs.live["party"] = [{
		"id": "EDRIC", "level": s.party_level, "xp": s.party_xp, "hp": 51,
		"mp_charges": s.mp_charges.duplicate(),
	}]
	gs.live["guest"] = sefa.duplicate()
	s.party_hp = 51
	_save_shrine(s)
	_assert_written_valid(gs, "slot_002", "shrine living lead + guest")
	s._write_pre_boss_checkpoint("WARDEN")
	_assert_written_valid(gs, "checkpoint", "checkpoint living lead + guest")
	eq(gs.write_suspend(), OK)
	_assert_written_valid(gs, "suspend", "suspend living lead + guest")
	_free(pair)
	_restore()

func _assert_written_valid(gs: Node, id: String, why: String) -> void:
	check(gs.backend.exists(id), "%s: file exists" % why)
	var r: Dictionary = gs.read(id)
	check(r.ok, "%s: %s" % [why, r.get("error", "read failed")])
	eq(SaveState.validation_error(r.data), "", "%s: SG-28 accepts the file we wrote" % why)

## TG-06: %.9Y is nanosecond mtime, so a same-bytes rewrite is detected.
func test_tg06_mtime_detects_same_bytes_rewrite() -> void:
	_install()
	var gs := _gs()
	var path := _plant_suspend(gs)
	var before_mtime := _file_mtime(path)
	check("." in before_mtime, "mtime has a fractional second (%.9Y)")
	var bytes := FileAccess.get_file_as_bytes(path)
	# A same-bytes rewrite must move nanosecond mtime; retry briefly if the
	# filesystem stamps both writes with the same value.
	var after_mtime := before_mtime
	for i in 20:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		after_mtime = _file_mtime(path)
		if after_mtime != before_mtime:
			break
		OS.delay_msec(1)
	check(after_mtime != before_mtime, "same-bytes rewrite changes %.9Y mtime")
	eq(FileAccess.get_file_as_bytes(path).hex_encode(), bytes.hex_encode())
	var snap_a := {"f": {"bytes": bytes, "mtime": before_mtime}}
	var snap_b := {"f": {"bytes": FileAccess.get_file_as_bytes(path), "mtime": after_mtime}}
	# The helper itself must report the mtime change (do not use eq, which fails the test).
	check(String(snap_a["f"]["mtime"]) != String(snap_b["f"]["mtime"]))
	_restore()

## SG-30: a legacy slot whose RNG is one 64-bit JSON number still loads if
## the rest of the file is valid. Continuation may be inexact.
func test_sg30_legacy_single_number_rng_still_loads() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	s.geld = 333
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	# Legacy dev-build shape: one number, not parts. 2^53+1 is already past
	# exact JSON-float range, so continuation may be inexact.
	body["_rng"] = 9007199254740993
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var loaded: Dictionary = gs.read("slot_001")
	check(loaded.ok, loaded.get("error", "legacy RNG slot must still load"))
	eq(SaveState.validation_error(loaded.data), "")
	s._load_newest_shrine_save()
	eq(s.state, &"field")
	eq(String(s.field_model.map.id), "TAMAR_DEV")
	eq(s.field_model.cell, Vector2i(7, 12))
	eq(s.geld, 333)
	# The session accepted the value (int or rounded float) without rejecting the file.
	check(s.rng != null)
	_free(pair)
	var pair2 := _cold_boot()
	eq(pair2[1].state, &"field", "SG-26 boot loads a legacy-RNG slot")
	eq(pair2[1].geld, 333)
	_free(pair2)
	_restore()

func _nell_edric_party() -> Array:
	return [
		{"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]},
		{"id": "EDRIC", "level": 3, "xp": 75, "hp": 64, "mp_charges": [2]},
	]

func _sefa_guest() -> Dictionary:
	return {"id": "SEFA", "level": 3, "xp": 0, "hp": PartyStats.stat("SEFA", 3, "hp"), "mp_charges": [2]}

func _set_live_party(s: PlaySession, members: Array, guest: Dictionary = {}) -> void:
	var gs := _gs()
	var pty: Array = []
	for m in members:
		pty.append((m as Dictionary).duplicate(true))
	gs.live["party"] = pty
	gs.live["guest"] = guest.duplicate(true)
	var lead: Dictionary = pty[0]
	s.party_level = int(lead.get("level", s.party_level))
	s.party_xp = int(lead.get("xp", s.party_xp))
	s.party_hp = int(lead.get("hp", s.party_hp))
	s.party_max_hp = PartyStats.stat(String(lead.id), s.party_level, "hp")
	if lead.get("mp_charges") is Array:
		s.mp_charges = lead.mp_charges.duplicate()

func _party_ids_hp(pty) -> Array:
	var out: Array = []
	if pty is Array:
		for m in pty:
			if m is Dictionary:
				out.append([String(m.get("id", "")), int(m.get("hp", -1))])
	return out

## QC-048: a [NELL 20, EDRIC 64] file keeps those ids, HP and order through
## load, shrine / checkpoint / suspend writes, and relaunch. The lead is not
## rewritten as EDRIC.
func test_qc048_non_edric_lead_roundtrips() -> void:
	_install()
	var want := _nell_edric_party()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body["party"] = want.duplicate(true)
	body["guest"] = {}
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	s._load_newest_shrine_save()
	eq(_party_ids_hp(gs.live.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]], "load keeps NELL as lead")
	eq(String(gs.live.party[0].id), "NELL")
	eq(s.party_hp, 20)
	_save_shrine(s)
	var shrine: Dictionary = gs.read("slot_002")
	check(shrine.ok, shrine.get("error", "shrine write of NELL-lead must pass SG-28"))
	eq(_party_ids_hp(shrine.data.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]])
	s._write_pre_boss_checkpoint("WARDEN")
	var ck: Dictionary = gs.load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	eq(_party_ids_hp(ck.data.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]], "checkpoint keeps NELL lead; EDRIC already above the floor")
	gs.state_provider = func(): return s.capture_state()
	eq(gs.write_suspend(), OK)
	var sus: Dictionary = gs.read("suspend")
	check(sus.ok, sus.get("error", ""))
	eq(_party_ids_hp(sus.data.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]])
	_free(pair)
	var pair2 := _cold_boot()
	eq(_party_ids_hp(_gs().live.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]], "relaunch keeps NELL lead")
	eq(pair2[1].party_hp, 20)
	_free(pair2)
	_restore()

func test_qc048_non_edric_lead_with_guest() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	var body: Dictionary = r.data.duplicate(true)
	body["party"] = _nell_edric_party()
	body["guest"] = _sefa_guest()
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	s._load_newest_shrine_save()
	eq(_party_ids_hp(gs.live.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]])
	eq(String(gs.live.guest.get("id", "")), "SEFA")
	_save_shrine(s)
	var again: Dictionary = gs.read("slot_002")
	check(again.ok, again.get("error", ""))
	eq(_party_ids_hp(again.data.party), [[ "NELL", 20 ], [ "EDRIC", 64 ]])
	eq(String(again.data.guest.get("id", "")), "SEFA")
	_free(pair)
	_restore()

## QC-049: an unknown party or guest id fails validation with no SCRIPT ERROR
## (we never look up a missing characters.csv row) and the file is skipped.
func test_qc049_unknown_character_id_is_skipped_cleanly() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body.party[0].id = "NO_SUCH_HERO"
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	eq(SaveState.validation_error(body), "unknown character")
	var bad: Dictionary = gs.read("slot_001")
	check(not bad.ok)
	eq(String(bad.get("error", "")), "unknown character")
	eq(gs.list_slots(), PackedStringArray(["slot_001"]))
	eq(String(gs.newest_manual_slot()), "", "unknown id is skipped")
	# Guest id is checked the same way; a living party keeps the file in the
	# "unknown character" bucket, not a script error.
	var body2: Dictionary = r.data.duplicate(true)
	body2["guest"] = {"id": "ORRIN", "level": 30, "xp": 0, "hp": 1, "mp_charges": [2]}
	eq(SaveState.validation_error(body2), "unknown character")
	_free(pair)
	_restore()

## QC-050: a string RNG value above 2^63 parses losslessly and sets both the
## state and the stream half. The continued stream matches.
func test_qc050_string_rng_above_2_pow_63_is_lossless() -> void:
	var rng := Pcg32.new()
	# Bit 63 set on both halves (unsigned values > 2^63).
	rng.import_parts([0x80000000, 0x01234567, 0x80000000, 0x89ABCDEF])
	var state_s := Pcg32.format_u64_dec(0x80000000, 0x01234567)
	var inc_s := Pcg32.format_u64_dec(0x80000000, 0x89ABCDEF)
	check(state_s.begins_with("92"), "decimal is above 2^63")
	var got_state: Array = Pcg32.parse_u64_dec(state_s)
	eq(got_state, [0x80000000, 0x01234567])
	eq(Pcg32.parse_u64_dec(inc_s), [0x80000000, 0x89ABCDEF])
	# Max unsigned 64-bit.
	eq(Pcg32.parse_u64_dec("18446744073709551615"), [0xFFFFFFFF, 0xFFFFFFFF])
	eq(Pcg32.format_u64_dec(0xFFFFFFFF, 0xFFFFFFFF), "18446744073709551615")
	var loaded := Pcg32.new()
	loaded.import_saved("%s,%s" % [state_s, inc_s])
	eq(loaded.export_parts(), rng.export_parts())
	eq(loaded.get_state(), rng.get_state())
	for i in 32:
		eq(loaded.next_u32(), rng.next_u32(), "draw %d" % i)
	# Four uint32 parts in a string also set both halves.
	var loaded4 := Pcg32.new()
	loaded4.import_saved("2147483648,19088743,2147483648,2309737967")
	var expect4 := Pcg32.new()
	expect4.import_parts([0x80000000, 0x01234567, 0x80000000, 0x89ABCDEF])
	eq(loaded4.export_parts(), expect4.export_parts())

## SG-31: a file where every party member is at HP 0 is rejected even if the
## guest is alive. Writers refuse to produce such a file.
func test_sg31_all_party_ko_with_live_guest_is_rejected() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body.party[0].hp = 0
	body["guest"] = _sefa_guest()
	eq(SaveState.validation_error(body), "bad hp", "guest does not count as the party")
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var bad: Dictionary = gs.read("slot_001")
	check(not bad.ok)
	eq(String(bad.get("error", "")), "bad hp")
	eq(String(gs.newest_manual_slot()), "", "all-party-KO file is skipped")
	# Writers must not emit such a file (write-then-validate / refuse).
	_set_live_party(s, [{
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 0, "mp_charges": s.mp_charges.duplicate(),
	}], _sefa_guest())
	s.party_hp = 0
	eq(gs.write_manual("slot_002", s.capture_state()), ERR_INVALID_DATA)
	check(not gs.backend.exists("slot_002"), "shrine writer refuses all-party-KO + guest")
	eq(gs.write_checkpoint("WARDEN", s.capture_state()), ERR_INVALID_DATA)
	check(not gs.has_checkpoint() or not gs.load_checkpoint().ok)
	gs.state_provider = func(): return s.capture_state()
	eq(gs.write_suspend(), ERR_INVALID_DATA)
	check(not gs.backend.exists("suspend") or not gs.read("suspend").ok)
	_free(pair)
	_restore()

## SG-32: A-01 tops up EDRIC only, on live state first, then the checkpoint
## is written from live so the file matches. NELL stays at 20; a KO'd Edric
## goes 0 to 42.
func test_sg32_warden_checkpoint_tops_edric_only_and_matches_live() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(9, 10)
	s.field_model.move_from = Vector2i(9, 11)
	s.field_model.facing = &"up"
	_set_live_party(s, [
		{"id": "EDRIC", "level": 3, "xp": 75, "hp": 0, "mp_charges": s.mp_charges.duplicate()},
		{"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]},
	])
	s._write_pre_boss_checkpoint("WARDEN")
	var gs := _gs()
	var floor_hp := PartyStats.hp_floor(PartyStats.stat("EDRIC", 3, "hp"), 60)
	eq(floor_hp, 42)
	eq(_party_ids_hp(gs.live.party), [[ "EDRIC", 42 ], [ "NELL", 20 ]], "live: Edric topped, NELL unchanged")
	eq(s.party_hp, 42)
	var ck: Dictionary = gs.load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	eq(_party_ids_hp(ck.data.party), [[ "EDRIC", 42 ], [ "NELL", 20 ]], "file matches live")
	# Field-for-field: the checkpoint body equals a fresh capture of live,
	# aside from the checkpoint stamp and the pre-trigger cell.
	var live_body: Dictionary = s.capture_state()
	for k in live_body.keys():
		if String(k).begins_with("_"):
			continue
		if k == "position" or k == "screen" or k == "facing":
			continue
		eq(ck.data.get(k), live_body.get(k), "checkpoint %s matches live" % k)
	eq(int(ck.data.position[0]), 8)
	eq(int(ck.data.position[1]), 11, "WAKE spawn [8,11] (bible 9c8512f8)")
	eq(String(ck.data.facing), "up")
	_free(pair)
	_restore()

func _starting_gear_ids() -> Dictionary:
	return {"weapon": "IRONSWD", "armor": "LEATHER", "helm": "HOOD"}

func _assert_not_starting_gear(g) -> void:
	if g is Dictionary:
		check(g != _starting_gear_ids(), "must not write Edric starting gear (LEATHER/HOOD/IRONSWD)")

## SG-36: writers always emit a gear key. Missing gear becomes {} (not starting gear).
func _assert_written_gear_keys(body: Dictionary, why: String) -> void:
	check(body.get("party") is Array, "%s: party is an array" % why)
	for i in body.party.size():
		var m = body.party[i]
		check(m is Dictionary and (m as Dictionary).has("gear"), "%s: party[%d] missing gear key" % [why, i])
		_assert_not_starting_gear(m.gear)
	var g = body.get("guest", {})
	if g is Dictionary and String(g.get("id", "")) != "":
		check(g.has("gear"), "%s: guest missing gear key" % why)
		_assert_not_starting_gear(g.gear)

func _with_written_gear(party: Array, guest: Dictionary) -> Dictionary:
	var out := {"party": [], "guest": guest.duplicate(true)}
	for m in party:
		out.party.append((m as Dictionary).duplicate(true))
	SaveState.ensure_written_gear(out)
	return out

## QC-051 / SG-36 helper: plant a slot, load it, write shrine/checkpoint/suspend,
## relaunch. Present gear (including {}) is kept exactly. A missing gear key is
## saved as {}, never as Edric starting gear. Every writer emits the gear key.
func _qc051_roundtrip(party: Array, guest: Dictionary) -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(7, 12)
	s.field_model.facing = &"up"
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	var planted: Array = []
	for m in party:
		planted.append((m as Dictionary).duplicate(true))
	body["party"] = planted
	body["guest"] = guest.duplicate(true)
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	s._load_newest_shrine_save()
	var loaded_party: Array = gs.live.party.duplicate(true)
	var loaded_guest: Dictionary = (gs.live.guest as Dictionary).duplicate(true) if gs.live.get("guest") is Dictionary else {}
	eq(_party_ids_hp(loaded_party), _party_ids_hp(planted))
	var expected: Dictionary = _with_written_gear(loaded_party, loaded_guest)
	_save_shrine(s)
	eq(gs.write_checkpoint("WARDEN", s.capture_state()), OK)
	gs.state_provider = func(): return s.capture_state()
	eq(gs.write_suspend(), OK)
	for id in ["slot_002", "checkpoint", "suspend"]:
		var written: Dictionary = gs.read(id)
		check(written.ok, written.get("error", "%s save after QC-051 load must be valid" % id))
		_assert_written_gear_keys(written.data, id)
		eq(written.data.party, expected.party, "%s keeps exact party (missing gear saved as {})" % id)
		eq(written.data.guest, expected.guest, "%s keeps exact guest (missing gear saved as {})" % id)
	_free(pair)
	var pair2 := _cold_boot()
	eq(_gs().live.party, expected.party, "relaunch keeps exact party")
	eq(_gs().live.get("guest", {}), expected.guest, "relaunch keeps exact guest")
	_free(pair2)
	_restore()

## QC-051: a non-Edric lead with gear {} must not be rewritten with starting gear.
func test_qc051_empty_gear_dict_roundtrips() -> void:
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2], "gear": {}}
	var edric := {"id": "EDRIC", "level": 3, "xp": 75, "hp": 64, "mp_charges": [2], "gear": {}}
	var guest := _sefa_guest()
	guest["gear"] = {}
	_qc051_roundtrip([nell, edric], guest)

## QC-051 / SG-36: a NELL or SEFA lead with no gear key is saved as gear {},
## never LEATHER/HOOD/IRONSWD. Every member and the guest gets a gear key.
func test_qc051_missing_gear_key_roundtrips() -> void:
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]}
	var edric := {"id": "EDRIC", "level": 3, "xp": 75, "hp": 64, "mp_charges": [2]}
	check(not nell.has("gear"))
	check(not edric.has("gear"))
	var guest := {"id": "SEFA", "level": 3, "xp": 0, "hp": PartyStats.stat("SEFA", 3, "hp"), "mp_charges": [2]}
	check(not guest.has("gear"))
	_qc051_roundtrip([nell, edric], guest)
	var sefa := {"id": "SEFA", "level": 3, "xp": 0, "hp": PartyStats.stat("SEFA", 3, "hp"), "mp_charges": [2]}
	var nell2 := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2]}
	check(not sefa.has("gear"))
	_qc051_roundtrip([sefa, nell2], {})

## QC-051: real (non-starting) gear on a non-Edric lead and a guest round-trips exactly.
func test_qc051_real_gear_and_guest_roundtrips() -> void:
	var nell := {
		"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2],
		"gear": {"weapon": "IRONSWD"},
	}
	var edric := {
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 64, "mp_charges": [2],
		"gear": {"armor": "LEATHER"},
	}
	var guest := {
		"id": "SEFA", "level": 3, "xp": 0, "hp": PartyStats.stat("SEFA", 3, "hp"),
		"mp_charges": [2], "gear": {"helm": "HOOD"},
	}
	_assert_not_starting_gear(nell.gear)
	_qc051_roundtrip([nell, edric], guest)
