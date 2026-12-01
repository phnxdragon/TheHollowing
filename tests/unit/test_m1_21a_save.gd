extends TestCase
## M1-21a: shrine slots, pre-boss checkpoint, wipe/WAKE, SG-21..SG-25, QC-042, QC-043.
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
	eq(int(r.data.position[0]), 9)
	eq(int(r.data.position[1]), 11, "saved on the step before the trigger")
	eq(String(r.data.map), "TAMAR_DEV")
	# Second load still works.
	eq(int(gs.load_checkpoint().data.party[0].hp), int(r.data.party[0].hp))
	_free(pair)
	_restore()

func test_warden_win_clears_checkpoint() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s._battle("WARDEN_FIGHT")
	var gs := _gs()
	check(gs.has_checkpoint())
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	check(not gs.has_checkpoint(), "CC-03: cleared when the Warden falls")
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
	eq(s.field_model.cell, Vector2i(9, 11))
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

func _device_file_bytes() -> Dictionary:
	var out := {}
	_collect_file_bytes(ROOT, "", out)
	return out

func _collect_file_bytes(dir: String, rel: String, out: Dictionary) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		var key := rel.path_join(f) if rel != "" else f
		out[key] = FileAccess.get_file_as_bytes(dir.path_join(f))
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
		eq((after[k] as PackedByteArray).hex_encode(), (before[k] as PackedByteArray).hex_encode(), "%s: %s is byte-identical" % [why, k])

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

## M1-21a boot always starts at naming, even when a valid shrine slot exists
## (no title/continue scene; that's M2). RETURN TO TITLE does the same, and
## still does not rewrite those files.
func test_sg23_return_to_title_with_valid_slot_still_names() -> void:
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
	eq(String(gs.newest_manual_slot()), "slot_001")
	check(gs.has_checkpoint())
	# With a valid slot, row 3 does not appear (LOAD SAVE is live). The boot
	# path itself is still naming on this branch.
	check(s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	eq(s._wipe_menu_keys(), PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD]))
	var before := _device_file_bytes()
	s._return_to_title()
	eq(_key(s), "CH1_NAMING_01", "M1-21a boot path names even when a valid slot exists")
	_assert_device_files_identical(before, _device_file_bytes(), "SG-23 valid-slot files untouched")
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

## QC-042: HP outside 1..max fails (0 without KO, over max, negative).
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
		body.party[0].ko = false
		eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
		var bad: Dictionary = gs.read("slot_001")
		check(not bad.ok, "hp %d must fail" % hp)
		eq(String(bad.get("error", "")), "bad hp")
	eq(gs.list_slots(), PackedStringArray(["slot_001"]), "bad slot stays on disk")
	eq(String(gs.newest_manual_slot()), "")
	_free(pair)
	_restore()

## QC-042: HP 0 is allowed only when that party member is KO'd.
func test_qc042_hp_zero_kod_allowed() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	_save_shrine(s)
	var gs := _gs()
	var r: Dictionary = gs.read("slot_001")
	check(r.ok, r.get("error", ""))
	var body: Dictionary = r.data.duplicate(true)
	body.party[0].hp = 0
	body.party[0].ko = true
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var ok: Dictionary = gs.read("slot_001")
	check(ok.ok, ok.get("error", "HP 0 + KO must be valid"))
	eq(String(gs.newest_manual_slot()), "slot_001")
	body.party[0].ko = false
	eq(gs.backend.write("slot_001", SaveCodec.encode(r.header, body)), OK)
	var bad: Dictionary = gs.read("slot_001")
	check(not bad.ok)
	eq(String(bad.get("error", "")), "bad hp")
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
	_save_shrine(s)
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
	var after_state := s.capture_state()
	eq(int(after_state.get("playtime_frames", -1)), 0)
	check(s.rng.export_parts() != old_rng, "RNG is re-seeded as a new run")
	eq(s.geld, start_geld)
	eq(s.party_hp, s.party_max_hp)
	eq(s.event_flags, {})
	eq(_key(s), "CH1_NAMING_01")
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
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 69, "mp_charges": [2], "ko": false,
	}]
	var hdr := SaveCodec.make_header("suspend", body, 1, "dev", 0)
	eq(gs.backend.write("suspend", SaveCodec.encode(hdr, body)), OK)
	var path := String(gs.backend.path_of("suspend"))
	var before := FileAccess.get_file_as_bytes(path)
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
	s.free()
	world.free()
	# A field start also leaves it untouched.
	var pair := _session("TAMAR_DEV")
	eq(FileAccess.get_file_as_bytes(path).hex_encode(), before.hex_encode())
	check(_key(pair[1]) != "SUSPEND_FAIL_01")
	_free(pair)
	_restore()

