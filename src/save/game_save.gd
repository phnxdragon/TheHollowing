## Autoload: save system front end (Pass 11 §5). M0-09 backend interface.
## - Manual slots: shrines only (game decides when), unlimited, synced, monotonic
##   save_counter (global per device: each write is max+1), header for cloud conflicts.
## - Suspend: written on quit / background / kill, deleted the moment it is loaded
##   (can't be kept or loaded twice). Battles suspend at the start of the round (the
##   state provider's job). Device-local.
## - Checkpoint: one autosave before each boss, overwritten each time; restore only,
##   no healing (the snapshot is restored as-is: HP, charges, token charge, Hunger,
##   flags, Mist tiles all revert). Rules per boss in data/maps/checkpoints.csv
##   (none in the Heart, none where a fight can't be lost). Device-local.
## - Wipe: offers WAKE AT CHECKPOINT and/or LOAD SAVE (wipe_options()).
extends Node

const CHECKPOINT_TABLE := "res://data/maps/checkpoints.csv"

var backend: SaveBackend = LocalSaveBackend.new()
var settings: SettingsStore
## Callable() -> Dictionary returning the current SaveState body, or null if no game is
## running. Set by the game loop; null in M0 (nothing to suspend yet).
var state_provider: Callable
## Live run body for the current PlaySession (hero name, event_flags, map). Empty until a
## session binds it. event_flags is a shared Dictionary with the session.
var live: Dictionary = {}

func hero_name() -> String:
	var n := String(live.get("hero_name", ""))
	return n if n != "" else "EDRIC"

func set_hero_name(n: String) -> void:
	if live.is_empty():
		live = SaveState.empty()
	live["hero_name"] = n

func bind_event_flags(flags: Dictionary) -> void:
	if live.is_empty():
		live = SaveState.empty()
	live["event_flags"] = flags

func _ready() -> void:
	settings = SettingsStore.shared()
	get_tree().auto_accept_quit = false

func _notification(what: int) -> void:
	# The `when` guard binds the whole comma-list, so PAUSED must be its own
	# branch. FOCUS_OUT is mobile-only (desktop focus loss is just alt-tab).
	# M1-21a: shrine / checkpoint / wipe only. Do not write a suspend (M1-21b).
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()

func _write(id: String, kind: String, data: Dictionary) -> Error:
	# 13:50 PT: the header counter is global per device; each write takes max+1.
	var counter := _max_existing_counter() + 1
	var hdr := SaveCodec.make_header(kind, data, counter, String(settings.get_value("device_id")))
	return backend.write(id, SaveCodec.encode(hdr, data))

func _max_existing_counter() -> int:
	var m := 0
	for id in list_slots():
		m = maxi(m, int(read_header(id).get("save_counter", 0)))
	for id in ["suspend", "checkpoint"]:
		if backend.exists(id):
			m = maxi(m, int(read_header(id).get("save_counter", 0)))
	return m

## Newest *valid* shrine save: highest save_counter, then latest utc_timestamp.
## Corrupt slots stay on disk and are skipped (SG-19).
func newest_manual_slot() -> String:
	var best := ""
	var best_c := -1
	var best_ts := ""
	for id in list_slots():
		var r: Dictionary = read(id)
		if not r.get("ok", false):
			continue
		var h: Dictionary = r.header
		var c := int(h.get("save_counter", 0))
		var ts := String(h.get("utc_timestamp", ""))
		if c > best_c or (c == best_c and ts >= best_ts):
			best_c = c
			best_ts = ts
			best = id
	return best

func read_header(id: String) -> Dictionary:
	var txt := backend.read(id)
	if txt == "":
		return {}
	var r := SaveCodec.decode(txt)
	return r.header if r.ok else {}

## {"ok","error","header","data"}; migrates old formats.
## A 0-byte file is "empty", not "missing". A format newer than this build
## (SG-20) is "future format": unreadable, never migrated as current.
func read(id: String) -> Dictionary:
	if not backend.exists(id):
		return {"ok": false, "error": "missing", "header": {}, "data": {}}
	var txt := backend.read(id)
	if txt == "":
		return {"ok": false, "error": "empty", "header": {}, "data": {}}
	var r := SaveCodec.decode(txt)
	if not r.ok:
		return r
	var ver := int(r.header.get("format_version", 0))
	if ver > SaveCodec.FORMAT_VERSION:
		return {"ok": false, "error": "future format", "header": r.header, "data": r.data}
	var m := SaveMigrations.migrate({"header": r.header, "data": r.data})
	if m.is_empty():
		return {"ok": false, "error": "no migration", "header": r.header, "data": {}}
	var missing := SaveState.missing_keys(m.data)
	if not missing.is_empty():
		return {"ok": false, "error": "missing keys %s" % [missing], "header": m.header, "data": {}}
	# QC-042: validate the whole body before any caller applies it (SG-19).
	var verr := SaveState.validation_error(m.data)
	if verr != "":
		return {"ok": false, "error": verr, "header": m.header, "data": m.data}
	return {"ok": true, "error": "", "header": m.header, "data": m.data}

# --- manual slots ------------------------------------------------------------------
func list_slots() -> PackedStringArray:
	return backend.list_slots()

func next_free_slot() -> String:
	var n := 1
	while backend.exists(SaveBackend.slot_id(n)):
		n += 1
	return SaveBackend.slot_id(n)

func write_manual(id: String, data: Dictionary) -> Error:
	assert(id.begins_with("slot_"))
	return _write(id, "manual", data)

func load_manual(id: String) -> Dictionary:
	return read(id)

# --- suspend -----------------------------------------------------------------------
func write_suspend() -> Error:
	if not state_provider.is_valid():
		return ERR_UNAVAILABLE
	var data = state_provider.call()
	if not (data is Dictionary):
		return ERR_UNAVAILABLE
	return _write("suspend", "suspend", data)

func has_suspend() -> bool:
	return backend.exists("suspend")

## Read a leftover suspend. A valid file stays on disk until consume_suspend()
## after a successful resume (QC-035 / 14:30). A future-format file is kept
## (SG-20) and is never discarded or rewritten here. Other bad forms are
## discarded (SG-19); the caller shows SUSPEND_FAIL_01.
func load_suspend() -> Dictionary:
	if not backend.exists("suspend"):
		return {"ok": false, "error": "missing", "header": {}, "data": {}}
	var r := read("suspend")
	if r.ok:
		return r
	if String(r.get("error", "")) == "future format":
		r["discarded"] = false
		r["kept"] = true
		return r
	backend.remove("suspend")
	r["discarded"] = true
	return r

## Delete the suspend after a successful resume. Replacing it via write_suspend
## also overwrites whatever was left (including a kept future-format file).
func consume_suspend() -> void:
	if backend.exists("suspend"):
		backend.remove("suspend")

# --- checkpoint --------------------------------------------------------------------
## Rule lookup: returns {"allowed": bool, "location": String}. Bosses not in the table
## get the general rule (a checkpoint before every boss, L3771) with no fixed location.
static func checkpoint_rule(boss_id: String, table: CsvTable = null) -> Dictionary:
	if table == null:
		table = CsvTable.load_file(CHECKPOINT_TABLE)
	for r in table.rows:
		if r["id"] == boss_id:
			return {"allowed": r["checkpoint"] == "1", "location": r["location"]}
	return {"allowed": true, "location": ""}

func write_checkpoint(boss_id: String, data: Dictionary) -> Error:
	if not checkpoint_rule(boss_id).allowed:
		return ERR_UNAUTHORIZED
	var d := data.duplicate(true)
	apply_checkpoint_topup(boss_id, d)
	d["_checkpoint_boss"] = boss_id
	return _write("checkpoint", "checkpoint", d)

## Pass 11 §5 A-01: before the Ch 1 Warden checkpoint is written, every party member's HP is
## raised to (max*pct+99)/100 if below it. HP only, never lowered. From Ch 2 on (D-24) nothing
## changes: gated by heal_rules.csv CHECKPOINT_TOPUP_LAST_CHAPTER and checkpoints.csv topup_pct.
## Returns true when any HP was raised (the GIRL box shows only then, Pass 7 §7 §6).
static func apply_checkpoint_topup(boss_id: String, body: Dictionary) -> bool:
	var pct := 0
	for r in CsvTable.load_file(CHECKPOINT_TABLE).rows:
		if r["id"] == boss_id:
			pct = int(r["topup_pct"])
	var last := DataTables.int_of("res://data/maps/heal_rules.csv", "CHECKPOINT_TOPUP_LAST_CHAPTER", "value")
	if pct <= 0 or int(body.get("chapter", 0)) > last:
		return false
	var raised := false
	for m in body.get("party", []):
		var f := PartyStats.hp_floor(PartyStats.max_hp(m), pct)
		if int(m.hp) < f:
			m.hp = f
			raised = true
	return raised

## Would the top-up raise anyone? (decides whether the GIRL box plays before the write)
static func checkpoint_topup_needed(boss_id: String, body: Dictionary) -> bool:
	return apply_checkpoint_topup(boss_id, body.duplicate(true))

func has_checkpoint() -> bool:
	if not backend.exists("checkpoint"):
		return false
	var r := read("checkpoint")
	if r.ok:
		return true
	# SG-20: a newer-format checkpoint greys WAKE and stays until the next write.
	if String(r.get("error", "")) == "future format":
		return false
	# SG-19: a bad checkpoint is discarded; WAKE is then greyed.
	backend.remove("checkpoint")
	return false

## Restore only: the snapshot comes back exactly as written (no healing, no refill).
## The checkpoint is NOT deleted on wake (you can wake there again). It is cleared when
## its boss falls (CC-03, SL ruling 2026-11-25) and overwritten at the next boss.
func load_checkpoint() -> Dictionary:
	var r := read("checkpoint")
	if not r.ok:
		# SG-20: never discard a future-format checkpoint.
		if String(r.get("error", "")) != "future format" and backend.exists("checkpoint"):
			backend.remove("checkpoint")
		return r
	r.data.erase("_checkpoint_boss")
	return r

## CC-03 (RESOLVED): the checkpoint is cleared when its boss falls, so a wipe anywhere
## else offers LOAD SAVE only.
func on_boss_defeated(boss_id: String) -> void:
	var r := read("checkpoint")
	if not r.ok or String(r.data.get("_checkpoint_boss", "")) == boss_id:
		backend.remove("checkpoint")

## Wipe prompt choices (L3776). Keys are string-table keys.
func wipe_options() -> PackedStringArray:
	var out: PackedStringArray = []
	if has_checkpoint():
		out.append("SYS_WIPE_WAKE_AT_CHECKPOINT")
	if newest_manual_slot() != "":
		out.append("SYS_WIPE_LOAD_SAVE")
	return out
