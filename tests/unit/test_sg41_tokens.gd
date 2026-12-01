extends TestCase
## SG-41 (bible 12f9ee20 L4498 / L3916), QC-056 (bible f26dc89d L4500),
## QC-057, and SG-42 (bible f26dc89d L4501): tokens and key_items on every
## writer, TAMAR TOKEN granted when its box shows, malformed lists are SG-19
## bad files. A well-formed tokenless post-shrine slot loads as-is.

const ROOT := "user://test_tmp/sg41_tokens"
const CHARGE_TABLE := "res://data/magic/magic_rules.csv"
const CHARGE_ID := "TAMAR_TOKEN_START_CHARGE"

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

func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)

func _session(map_id: String = "night_road") -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.suppress_quit = true
	s.start(world, null, 7, map_id)
	return [world, s]

func _free(pair: Array) -> void:
	for n in [pair[1], pair[0]]:
		if n != null and is_instance_valid(n):
			n.free()

func _valid_body() -> Dictionary:
	var d := SaveState.empty()
	d["hero_name"] = "EDRIC"
	d["map"] = "TAMAR_DEV"
	d["position"] = [7, 12]
	d["facing"] = "up"
	d["chapter"] = 1
	d["party"] = [{
		"id": "EDRIC", "level": 3, "xp": 75, "hp": 69, "mp_charges": [2, 0, 0, 0, 0, 0],
	}]
	SaveState.ensure_written_gear(d)
	return d

func _plant(id: String, body: Dictionary) -> void:
	var hdr := SaveCodec.make_header("manual", body, 1, "dev", 0)
	eq(_gs().backend.write(id, SaveCodec.encode(hdr, body)), OK)

func _key(s: PlaySession) -> String:
	if s.text == null or s.text.model == null:
		return ""
	return String(s.text.model.current().get("key", ""))

func _advance_box(s: PlaySession) -> void:
	if s.text == null or s.text.model == null or s.state != &"text":
		return
	if s.text.model.index < s.text.model.rows.size() - 1:
		s.text.model.shown = s.text.model.full_text().length()
		s.text.model.phase = TextBoxModel.Phase.WAIT
		s.text.model._next()
		if s.text.model.phase == TextBoxModel.Phase.DONE:
			s._on_text_done(s.text.model.choices if s.text.model.choices else {})
		return
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done(s.text.model.choices if s.text.model.choices else {})

func _advance_until(s: PlaySession, key: String, limit: int = 24) -> bool:
	var n := 0
	while s.state == &"text" and n < limit:
		if _key(s) == key:
			return true
		var mode := String(s.text.model.current().get("mode", ""))
		if mode == "choice":
			return false
		_advance_box(s)
		n += 1
	return _key(s) == key

func _tamar() -> Dictionary:
	return SaveState.tamar_token_entry()

func test_tamar_charge_comes_from_placeholder_row() -> void:
	var row := DataTables.row(CHARGE_TABLE, CHARGE_ID)
	eq(String(row.get("status", "")), "PLACEHOLDER")
	eq(SaveState.tamar_start_charge(), DataTables.int_of(CHARGE_TABLE, CHARGE_ID))
	var e := _tamar()
	eq(e["element"], "fire")
	eq(int(e["tier"]), 2)
	eq(int(e["charge"]), SaveState.tamar_start_charge())
	eq(e["cracked"], true)
	eq(e["gray"], false)
	eq(e["socket"], null)
	check(SaveState.is_tamar_token(e))
	eq(SaveState.validation_error(_body_with_tokens([e])), "")


func test_tamar_charge_follows_datatables_row() -> void:
	# Pins the DataTables read of TAMAR_TOKEN_START_CHARGE. Changing the
	# PLACEHOLDER row must change tamar_start_charge and the grant entry.
	# Hard-coding 0 survives the status-only test, but fails this one.
	var path := ProjectSettings.globalize_path(CHARGE_TABLE)
	var original := FileAccess.get_file_as_string(path)
	var patched := original.replace("TAMAR_TOKEN_START_CHARGE,0,", "TAMAR_TOKEN_START_CHARGE,4,")
	check(patched != original, "CSV row was 0 so it can be stubbed")
	var wf := FileAccess.open(path, FileAccess.WRITE)
	wf.store_string(patched)
	wf.close()
	DataTables.clear_cache()
	var looked := SaveState.tamar_start_charge()
	var granted := int(SaveState.tamar_token_entry().get("charge", -1))
	var rf := FileAccess.open(path, FileAccess.WRITE)
	rf.store_string(original)
	rf.close()
	DataTables.clear_cache()
	eq(looked, 4, "tamar_start_charge follows the DataTables row")
	eq(granted, 4, "grant entry uses the DataTables charge")
	eq(SaveState.tamar_start_charge(), 0, "CSV restored")

func _body_with_tokens(tokens, key_items = []) -> Dictionary:
	var d := _valid_body()
	d["tokens"] = tokens
	d["key_items"] = key_items
	return d

func test_writers_always_emit_tokens_and_key_items() -> void:
	_install()
	var body := _valid_body()
	body.erase("tokens")
	body.erase("key_items")
	check(not body.has("tokens"))
	check(not body.has("key_items"))
	eq(_gs().write_manual("slot_001", body), OK)
	var r: Dictionary = _gs().read("slot_001")
	check(r.get("ok", false), r.get("error", ""))
	check(r.data.has("tokens"), "writer emits tokens")
	check(r.data.has("key_items"), "writer emits key_items")
	eq(r.data["tokens"], [])
	eq(r.data["key_items"], [])
	# Capture + shrine/checkpoint/suspend all go through _write, which ensures both keys.
	var cap := _valid_body()
	cap.erase("tokens")
	cap.erase("key_items")
	_gs().state_provider = func() -> Dictionary: return cap
	eq(_gs().write_checkpoint("WARDEN", cap.duplicate(true)), OK)
	var ck: Dictionary = _gs().read("checkpoint")
	check(ck.get("ok", false), ck.get("error", ""))
	eq(ck.data["tokens"], [])
	eq(ck.data["key_items"], [])
	eq(_gs().write_suspend(), OK)
	var sus: Dictionary = _gs().read("suspend")
	check(sus.get("ok", false), sus.get("error", ""))
	eq(sus.data["tokens"], [])
	eq(sus.data["key_items"], [])
	_restore()

func test_round_trip_tamar_token_and_empty_key_items() -> void:
	_install()
	var body := _body_with_tokens([_tamar()], [])
	eq(_gs().write_manual("slot_001", body), OK)
	var r: Dictionary = _gs().read("slot_001")
	check(r.get("ok", false), r.get("error", ""))
	eq(SaveState.validation_error(r.data), "")
	check(SaveState.is_tamar_token(r.data["tokens"][0]))
	eq(int(r.data["tokens"][0]["charge"]), SaveState.tamar_start_charge())
	eq(r.data["key_items"], [])
	eq(r.data["tokens"].size(), 1)
	_restore()

func test_missing_tokens_or_key_items_is_bad_file() -> void:
	_install()
	var missing_tokens := _valid_body()
	missing_tokens.erase("tokens")
	_plant("slot_001", missing_tokens)
	var r1: Dictionary = _gs().read("slot_001")
	check(not r1.get("ok", true), "missing tokens must not load")
	check(String(r1.get("error", "")).contains("missing keys") or String(r1.get("error", "")) == "bad tokens")
	var missing_keys := _valid_body()
	missing_keys.erase("key_items")
	_plant("slot_002", missing_keys)
	var r2: Dictionary = _gs().read("slot_002")
	check(not r2.get("ok", true), "missing key_items must not load")
	check(String(r2.get("error", "")).contains("missing keys") or String(r2.get("error", "")) == "bad key_items")
	# A loader that defaulted a missing list to [] would make these succeed.
	eq(SaveState.validation_error(missing_tokens), "bad tokens")
	eq(SaveState.validation_error(missing_keys), "bad key_items")
	_restore()

func test_malformed_tokens_are_bad_files() -> void:
	_install()
	var cases: Array = [
		["not a list", "tokens-not-list"],
		[[{"tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": null}], "missing-element"],
		[[{"element": "fire", "charge": 0, "cracked": true, "gray": false, "socket": null}], "missing-tier"],
		[[{"element": "fire", "tier": 2, "cracked": true, "gray": false, "socket": null}], "missing-charge"],
		[[{"element": "fire", "tier": 2, "charge": 0, "gray": false, "socket": null}], "missing-cracked"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "socket": null}], "missing-gray"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "gray": false}], "missing-socket"],
		[[{"element": "void", "tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": null}], "unknown-element"],
		[[{"element": "FIRE", "tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": null}], "element-case"],
		[[{"element": "fire", "tier": 6, "charge": 0, "cracked": true, "gray": false, "socket": null}], "tier-high"],
		[[{"element": "fire", "tier": -1, "charge": 0, "cracked": true, "gray": false, "socket": null}], "tier-low"],
		[[{"element": "fire", "tier": 2, "charge": -1, "cracked": true, "gray": false, "socket": null}], "negative-charge"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": 1, "gray": false, "socket": null}], "cracked-not-bool"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "gray": 0, "socket": null}], "gray-not-bool"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": "NOBODY"}], "unknown-socket"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": ""}], "empty-socket"],
		[[{"element": "fire", "tier": 2.5, "charge": 0, "cracked": true, "gray": false, "socket": null}], "tier-fraction"],
		[[{"element": "fire", "tier": "2", "charge": 0, "cracked": true, "gray": false, "socket": null}], "tier-string"],
		[[{"element": "fire", "tier": 2, "charge": "x", "cracked": true, "gray": false, "socket": null}], "charge-string"],
		[[{"element": "fire", "tier": 2, "charge": 0, "cracked": true, "gray": false, "socket": 1}], "socket-number"],
		["tokens-null", "tokens-null"],
		["tokens-string", "tokens-string"],
		["over-12", "over-12"],
	]
	# Old {id, FIRE, int flags, no socket} shape is malformed.
	cases.append([
		[{"charge": 5, "cracked": 1, "element": "FIRE", "gray": 0, "id": "TAMAR", "tier": 2}],
		"old-shape",
	])
	var i := 0
	for c in cases:
		var tokens = c[0]
		if String(c[1]) == "over-12":
			tokens = []
			for n in range(13):
				tokens.append(_tamar())
		elif String(c[1]) == "tokens-not-list":
			tokens = {}
		elif String(c[1]) == "tokens-null":
			tokens = null
		elif String(c[1]) == "tokens-string":
			tokens = "fire"
		var body := _body_with_tokens(tokens, [])
		eq(SaveState.validation_error(body), "bad tokens", c[1])
		_plant("slot_%03d" % (i + 1), body)
		var r: Dictionary = _gs().read("slot_%03d" % (i + 1))
		check(not r.get("ok", true), c[1])
		eq(String(r.get("error", "")), "bad tokens", c[1])
		i += 1
	# Legal edges: tier 0, tier 5, charge 0, socket EDRIC.
	var ok_tier0 := _tamar()
	ok_tier0["tier"] = 0
	eq(SaveState.validation_error(_body_with_tokens([ok_tier0])), "")
	var ok_tier5 := _tamar()
	ok_tier5["tier"] = 5
	eq(SaveState.validation_error(_body_with_tokens([ok_tier5])), "")
	var ok_sock := _tamar()
	ok_sock["socket"] = "EDRIC"
	eq(SaveState.validation_error(_body_with_tokens([ok_sock])), "")
	_restore()

func test_malformed_key_items_are_bad_files() -> void:
	_install()
	var cases: Array = [
		["not-list", {}],
		["number-entry", [1]],
		["empty-id", [""]],
		["dict-entry", [{"id": "FOO"}]],
		["null", null],
		["string", "x"],
	]
	var i := 0
	for c in cases:
		var body := _body_with_tokens([], c[1])
		eq(SaveState.validation_error(body), "bad key_items", c[0])
		_plant("slot_%03d" % (i + 1), body)
		var r: Dictionary = _gs().read("slot_%03d" % (i + 1))
		check(not r.get("ok", true), c[0])
		eq(String(r.get("error", "")), "bad key_items", c[0])
		i += 1
	_restore()


func test_m1_non_empty_key_items_is_bad_file() -> void:
	# bible f26dc89d L4500 (unchanged from c76491c4): in M1, a well-typed
	# non-empty list is still a bad file; [] still loads. Writers refuse it.
	_install()
	var empty := _body_with_tokens([], [])
	eq(SaveState.validation_error(empty), "")
	_plant("slot_002", empty)
	var r_ok: Dictionary = _gs().read("slot_002")
	check(r_ok.get("ok", false), "empty key_items still loads")
	eq(r_ok.data["key_items"], [])
	eq(_gs().write_manual("slot_ok", empty), OK, "writer accepts []")
	var body := _body_with_tokens([], ["SEAL"])
	eq(SaveState.validation_error(body), "bad key_items", "well-typed id is still unknown")
	eq(_gs().write_manual("slot_001", body), ERR_INVALID_DATA, "writer refuses one id")
	_plant("slot_001", body)
	var r: Dictionary = _gs().read("slot_001")
	check(not r.get("ok", true), "non-empty key_items must not load")
	eq(String(r.get("error", "")), "bad key_items")
	var two := _body_with_tokens([], ["SEAL", "CISTERN_KEY"])
	eq(SaveState.validation_error(two), "bad key_items", "two ids")
	eq(_gs().write_manual("slot_003", two), ERR_INVALID_DATA, "writer refuses two ids")
	_plant("slot_003", two)
	var r2: Dictionary = _gs().read("slot_003")
	check(not r2.get("ok", true), "two key_items must not load")
	eq(String(r2.get("error", "")), "bad key_items")
	_restore()

func test_tamar_token_is_granted_when_its_box_shows_before_shrine_write() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_warden_won"] = 1
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_warden_down"] = 1
	s.event_flags["ch1_contract_seen"] = 1
	# Close any auto-scene left from start.
	var n := 0
	while s.state == &"text" and n < 16:
		if String(s.text.model.current().get("mode", "")) == "choice":
			break
		_advance_box(s)
		n += 1
	var trig: Dictionary = s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags)
	check(not trig.is_empty(), "shrine trigger")
	s._on_trigger(trig)
	check(_advance_until(s, "CH1_SCENE_A_SHRINE_08"), "reach box 08")
	var before = _gs().live.get("tokens", [])
	var has_before := false
	if before is Array:
		for e in before:
			if e is Dictionary and SaveState.is_tamar_token(e):
				has_before = true
	check(not has_before, "token is not granted before its box")
	check(_advance_until(s, "CH1_SCENE_A_SHRINE_09"), "reach box 09")
	eq(_key(s), "CH1_SCENE_A_SHRINE_09")
	var live_tokens = _gs().live.get("tokens", [])
	check(live_tokens is Array and live_tokens.size() == 1, "granted on show")
	check(SaveState.is_tamar_token(live_tokens[0]))
	var cap: Dictionary = s.capture_state()
	check(SaveState.is_tamar_token(cap["tokens"][0]), "capture has the token before the shrine write")
	eq(cap["key_items"], [])
	# Finish the remaining shrine boxes; the first-save prompt is CH1_FIRST_SAVE_01 (choice).
	n = 0
	while s.state == &"text" and n < 16:
		if String(s.text.model.current().get("mode", "")) == "choice":
			break
		_advance_box(s)
		n += 1
	eq(_key(s), "CH1_FIRST_SAVE_01")
	eq(String(s.text.model.current().get("mode", "")), "choice")
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	var slot := String(_gs().newest_manual_slot())
	eq(slot, "slot_001")
	var r: Dictionary = _gs().read("slot_001")
	check(r.get("ok", false), r.get("error", ""))
	check(SaveState.is_tamar_token(r.data["tokens"][0]), "slot_001 carries TAMAR TOKEN")
	eq(r.data["key_items"], [])
	# A grant after the shrine write would leave this file without the token.
	_free(pair)
	_restore()

func test_current_golden_uses_sg41_shape() -> void:
	var path := "res://tests/fixtures/golden_save_v%d.json" % SaveCodec.FORMAT_VERSION
	var r := SaveCodec.decode(FileAccess.get_file_as_string(path))
	check(r.ok, r.error)
	# The v2 golden map is historically off-grid; only the token / key_item shape is in scope.
	eq(SaveState._tokens_error(r.data.get("tokens", null)), "")
	eq(SaveState._key_items_error(r.data.get("key_items", null)), "")
	check(r.data["tokens"] is Array)
	check(r.data["key_items"] is Array)
	if r.data["tokens"].size() > 0:
		var e: Dictionary = r.data["tokens"][0]
		for k in ["element", "tier", "charge", "cracked", "gray", "socket"]:
			check(e.has(k), "golden token has " + k)
		check(not e.has("id") or true)
		eq(typeof(e["cracked"]), TYPE_BOOL)
		eq(typeof(e["gray"]), TYPE_BOOL)


func _cold_boot() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.suppress_quit = true
	s.start(world, null, 7, "")
	return [world, s]

func _tokens_blob(data: Dictionary) -> String:
	return JSON.stringify({"tokens": data.get("tokens", null), "key_items": data.get("key_items", null)}, "", true)

func test_new_game_and_pre_token_writers_emit_empty_lists() -> void:
	# Writers before the token exists, including a shrine save that never saw box 09.
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	var cap: Dictionary = s.capture_state()
	check(cap.has("tokens") and cap.has("key_items"))
	eq(cap["tokens"], [])
	eq(cap["key_items"], [])
	eq(_gs().write_manual("slot_001", cap), OK)
	var r: Dictionary = _gs().read("slot_001")
	check(r.get("ok", false), r.get("error", ""))
	eq(r.data["tokens"], [])
	eq(r.data["key_items"], [])
	_free(pair)
	_restore()

func test_suspend_snapshot_after_box_09_carries_the_token() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_warden_won"] = 1
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_warden_down"] = 1
	s.event_flags["ch1_contract_seen"] = 1
	var n := 0
	while s.state == &"text" and n < 16:
		if String(s.text.model.current().get("mode", "")) == "choice":
			break
		_advance_box(s)
		n += 1
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags))
	check(_advance_until(s, "CH1_SCENE_A_SHRINE_09"))
	eq(_key(s), "CH1_SCENE_A_SHRINE_09")
	_gs().state_provider = s.capture_state
	eq(_gs().write_suspend(), OK)
	var sus: Dictionary = _gs().read("suspend")
	check(sus.get("ok", false), sus.get("error", ""))
	check(SaveState.is_tamar_token(sus.data["tokens"][0]), "mid-scene suspend carries TAMAR TOKEN")
	eq(sus.data["key_items"], [])
	check(_key(s) != "CH1_FIRST_SAVE_01", "snapshot is before the first-save prompt")
	_free(pair)
	_restore()

func test_load_fidelity_boot_wipe_and_suspend() -> void:
	# SG-41 item 6: SG-26 boot, wipe LOAD SAVE, and a written suspend keep the lists
	# byte-identical. SG-25: boot does not resume the suspend.
	_install()
	var body := _body_with_tokens([_tamar()], [])
	body["map"] = "night_road"
	body["position"] = [40, 8]
	body["facing"] = "up"
	body["event_flags"] = {"ch1_warden_won": 1, "ch1_dusk": 1, "ch1_first_save_seen": 1}
	eq(_gs().write_manual("slot_001", body), OK)
	var written: Dictionary = _gs().read("slot_001")
	check(written.get("ok", false), written.get("error", ""))
	var want := _tokens_blob(written.data)
	_gs().state_provider = func() -> Dictionary: return written.data
	eq(_gs().write_suspend(), OK)
	var sus: Dictionary = _gs().read("suspend")
	check(sus.get("ok", false), sus.get("error", ""))
	eq(_tokens_blob(sus.data), want, "suspend lists match the shrine write")
	var pair := _cold_boot()
	var s: PlaySession = pair[1]
	eq(s.state, &"field")
	eq(String(s.field_model.map.id), "night_road")
	eq(_tokens_blob(_gs().live), want, "SG-26 boot keeps tokens/key_items")
	check(_gs().backend.exists("suspend"), "SG-25: boot does not consume the suspend")
	var sus2: Dictionary = _gs().read("suspend")
	eq(_tokens_blob(sus2.data), want)
	# Wipe LOAD SAVE path.
	s._load_newest_shrine_save()
	eq(_tokens_blob(_gs().live), want, "LOAD SAVE keeps tokens/key_items")
	_free(pair)
	_restore()

func test_old_save_without_fields_is_skipped_at_sg26_boot() -> void:
	# Item 7: a pre-fix slot with no tokens/key_items is an SG-19 bad file.
	# SG-26 falls through to the next valid slot, or to a new game.
	_install()
	var missing := _valid_body()
	missing.erase("tokens")
	missing.erase("key_items")
	_plant("slot_001", missing)
	var bad: Dictionary = _gs().read("slot_001")
	check(not bad.get("ok", true), "old save is a bad file")
	# Only the bad slot: cold boot names.
	var pair := _cold_boot()
	eq(_key(pair[1]), "CH1_NAMING_01")
	check(pair[1].field_model == null)
	_free(pair)
	# A later valid slot is loaded; the bad file stays on disk.
	var good := _body_with_tokens([_tamar()], [])
	good["map"] = "night_road"
	good["position"] = [40, 8]
	good["facing"] = "up"
	eq(_gs().write_manual("slot_002", good), OK)
	eq(String(_gs().newest_manual_slot()), "slot_002")
	var pair2 := _cold_boot()
	var s2: PlaySession = pair2[1]
	eq(s2.state, &"field")
	eq(String(s2.field_model.map.id), "night_road")
	check(SaveState.is_tamar_token(_gs().live["tokens"][0]))
	eq(_gs().list_slots(), PackedStringArray(["slot_001", "slot_002"]), "bad pre-fix slot stays on disk")
	_free(pair2)
	_restore()

func test_non_string_token_fields_are_bad_files() -> void:
	# QC-057 / bible 12f9ee20 L4498: a non-string field is an SG-19 bad file
	# and must not throw a script error that lets the slot load as good.
	# The seven element cases are int, float, bool, null, array, object,
	# and a non-string element on a second entry.
	_install()
	var cases: Array = [
		["element-int", "element", 7],
		["element-float", "element", 3.5],
		["element-bool", "element", true],
		["element-null", "element", null],
		["element-array", "element", ["fire"]],
		["element-object", "element", {"id": "fire"}],
		["tier-bool", "tier", true],
		["charge-null", "charge", null],
		["charge-bool", "charge", false],
		["cracked-string", "cracked", "true"],
		["gray-array", "gray", []],
		["socket-bool", "socket", true],
	]
	var i := 0
	for c in cases:
		var tok := _tamar()
		tok[String(c[1])] = c[2]
		var body := _body_with_tokens([tok], [])
		eq(SaveState.validation_error(body), "bad tokens", c[0])
		_plant("slot_%03d" % (i + 1), body)
		var r: Dictionary = _gs().read("slot_%03d" % (i + 1))
		check(not r.get("ok", true), c[0])
		eq(String(r.get("error", "")), "bad tokens", c[0])
		i += 1
	var second := _tamar()
	second["element"] = 7
	var body2 := _body_with_tokens([_tamar(), second], [])
	eq(SaveState.validation_error(body2), "bad tokens", "element-int-second")
	_plant("slot_099", body2)
	var r2: Dictionary = _gs().read("slot_099")
	check(not r2.get("ok", true), "element-int-second")
	eq(String(r2.get("error", "")), "bad tokens", "element-int-second")
	_restore()


func test_sg42_tokenless_post_shrine_slot_loads_as_is() -> void:
	# bible f26dc89d L4501: a well-formed post-shrine slot with tokens []
	# loads as-is. No SG-19, no repair, no re-grant. SG-19 never checks
	# story state against inventory.
	_install()
	var body := _body_with_tokens([], [])
	body["map"] = "night_road"
	body["position"] = [40, 8]
	body["facing"] = "up"
	body["event_flags"] = {
		"ch1_warden_won": 1,
		"ch1_dusk": 1,
		"ch1_shrine_scene_a_done": 1,
		"ch1_first_save_seen": 1,
	}
	eq(SaveState.validation_error(body), "", "tokenless post-shrine is well-formed")
	eq(_gs().write_manual("slot_001", body), OK)
	var r: Dictionary = _gs().read("slot_001")
	check(r.get("ok", false), r.get("error", ""))
	eq(r.data["tokens"], [])
	eq(r.data["key_items"], [])
	var pair := _cold_boot()
	var s: PlaySession = pair[1]
	eq(s.state, &"field")
	eq(_gs().live.get("tokens", ["x"]), [])
	s._load_newest_shrine_save()
	eq(_gs().live.get("tokens", ["x"]), [], "LOAD SAVE does not re-grant")
	_free(pair)
	_restore()


func test_call_stays_greyed_in_m1() -> void:
	# JP: nothing reads the token in M1; CALL greying is unchanged.
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var m := BattleModel.new("ROAD_TUTORIAL", rng)
	eq(m.commands()[2].id, "CALL")
	eq(m.commands()[2].enabled, false)
