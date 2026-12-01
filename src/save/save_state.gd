## Shape of a save body (Pass 11 §5 "What's saved"). Values are filled by the game at
## runtime from data/ (e.g. the 50 G start comes from data/stats/economy.csv); this file
## only fixes the keys and value types. Integers only (Pass 11 §7). No absolute paths
## or device data in the body (device id lives in the header only).
class_name SaveState
extends RefCounted

const TOKENS := 12          # L3787 / Pass 9 caps
const MIST_ZONES := 64      # L3790

## Every key a body must carry (validation + golden-fixture test).
const REQUIRED_KEYS: PackedStringArray = [
	"hero_name", "party", "items", "gear_bag", "key_items", "tokens", "companions",
	"hunger", "geld", "regions_lost", "mist_zones", "town_text", "ledger", "returns",
	"hush_tiles", "chapter", "event_flags", "chest_flags", "position", "facing", "map", "vehicle",
	"playtime_frames", "superboss_flags", "epilogue_flags",
]
## Per Pass 11 §5 "Settings (text speed, aspect, volume)" are in the slot list, but the
## binding cloud rule keeps settings in a separate non-synced file; they live in
## SettingsStore. (Recorded in docs/conflicts.md as an implementation note.)

static func empty() -> Dictionary:
	var tokens: Array = []
	var zones: Array = []
	for i in MIST_ZONES:
		zones.append(0)   # 0 clear / 1 misted / 2 breathing / 3 repainted
	return {
		"hero_name": "",
		"party": [],            # [{id, level, xp, hp, mp_charges:[6], gear:{weapon,armor,helm,charm,token}}]
		"guest": {},            # SG-29: 5th slot, one guest or empty; not in REQUIRED_KEYS (old files omit it)
		"items": [],            # [[item_id, count]] (16 kinds x 9)
		"gear_bag": [],         # [gear_id] (24)
		"key_items": [],        # [key_id]
		"tokens": tokens,       # [{element, tier, charge, cracked, gray, socket}] (<= 12, SG-41 / L3916)
		"companions": [],       # [{id, level, xp}]
		"hunger": 0,
		"geld": 0,              # cap 999,999 (L3789)
		"regions_lost": 0,
		"mist_zones": zones,
		"town_text": {},        # town_id -> 0 Fresh / 1 Fading / 2 Gone / 3 Restored
		"ledger": {},           # name_id -> 0 unwritten / 1 written / 2 gone / 3 returned
		"returns": {},          # return_id -> 0/1 (Ottilie, 4 required, 4 optional, Ilse)
		"hush_tiles": 0,
		"chapter": 0,
		"event_flags": {},
		"chest_flags": {},
		"position": [0, 0],
		"facing": "down",
		"map": "",
		"vehicle": "",
		"playtime_frames": 0,   # 60 per second
		"superboss_flags": {},
		"epilogue_flags": {},
	}

static func missing_keys(body: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for k in REQUIRED_KEYS:
		if not body.has(k):
			out.append(k)
	return out

## QC-042 / bible 5e95399e: a slot or checkpoint fails if its position is off
## its map, its bag holds an unknown item id, or any HP is outside 1..max
## (0 is allowed only for a KO'd party member). Empty string means valid.
static func validation_error(body: Dictionary) -> String:
	var map_id := String(body.get("map", ""))
	var maps: Dictionary = DataTables.table("res://data/maps/field_maps.csv")
	var pos = body.get("position", [])
	if map_id == "" or not maps.has(map_id):
		return "off map"
	var file := String(maps[map_id].get("file", ""))
	if file == "" or not FileAccess.file_exists(file):
		return "off map"
	if not (pos is Array) or pos.size() < 2:
		return "off map"
	var fmap := FieldMap.load_map(map_id)
	if not fmap.in_bounds(Vector2i(int(pos[0]), int(pos[1]))):
		return "off map"
	var catalog: Dictionary = DataTables.table("res://data/items/items.csv")
	var bag = body.get("items", [])
	if bag is Array:
		for e in bag:
			if not (e is Array) or e.is_empty():
				return "unknown item"
			var iid := String(e[0])
			if iid != "" and not catalog.has(iid):
				return "unknown item"
	# SG-28 / SG-31: HP 0 is the KO state. The guest never counts as the party.
	# A file in which every *party* member is at HP 0 fails even if the guest
	# is alive. HP < 0 or > max fails. QC-049: unknown ids fail cleanly
	# (no SCRIPT ERROR from a missing characters.csv row).
	var roster: Dictionary = DataTables.table("res://data/stats/characters.csv")
	var party = body.get("party", [])
	var any_alive := false
	var party_n := 0
	if party is Array:
		for m in party:
			if not (m is Dictionary):
				continue
			var err := _member_hp_error(m, roster)
			if err != "":
				return err
			party_n += 1
			if int(m.get("hp", 0)) >= 1:
				any_alive = true
	var guest = body.get("guest", {})
	if guest is Dictionary and String(guest.get("id", "")) != "":
		var gerr := _member_hp_error(guest, roster)
		if gerr != "":
			return gerr
	if party_n > 0 and not any_alive:
		return "bad hp"
	# SG-41: missing or malformed tokens / key_items is an SG-19 bad file. No substitution.
	# bible f26dc89d L4500: in M1 a non-empty key_items list is also a bad file.
	var terr := _tokens_error(body.get("tokens", null))
	if terr != "":
		return terr
	var kerr := _key_items_error(body.get("key_items", null))
	if kerr != "":
		return kerr
	return ""

## SG-41 / L4498: every writer always emits `tokens` and `key_items`.
## Missing keys become []. Present values (including a malformed list) are
## kept exactly; validation_error rejects a bad body and the write is refused.
static func ensure_written_tokens_and_key_items(body: Dictionary) -> void:
	if not body.has("tokens"):
		body["tokens"] = []
	if not body.has("key_items"):
		body["key_items"] = []

## TAMAR TOKEN as ruled at L4498. Charge comes from the PLACEHOLDER data row;
## never a hard-coded number.
const TAMAR_START_CHARGE_TABLE := "res://data/magic/magic_rules.csv"
const TAMAR_START_CHARGE_ID := "TAMAR_TOKEN_START_CHARGE"

static func tamar_start_charge() -> int:
	return DataTables.int_of(TAMAR_START_CHARGE_TABLE, TAMAR_START_CHARGE_ID)

static func tamar_token_entry() -> Dictionary:
	return {
		"element": "fire",
		"tier": 2,
		"charge": tamar_start_charge(),
		"cracked": true,
		"gray": false,
		"socket": null,
	}

static func is_tamar_token(e: Dictionary) -> bool:
	if typeof(e.get("element", null)) != TYPE_STRING:
		return false
	if String(e["element"]).to_lower() != "fire":
		return false
	if not _is_int(e.get("tier", null)) or int(e["tier"]) != 2:
		return false
	if typeof(e.get("cracked", null)) != TYPE_BOOL or not e["cracked"]:
		return false
	if typeof(e.get("gray", null)) != TYPE_BOOL or e["gray"]:
		return false
	if e.get("socket", "missing") != null:
		return false
	if not _is_int(e.get("charge", null)) or int(e["charge"]) != tamar_start_charge():
		return false
	return true

static func known_token_elements() -> Dictionary:
	var out := {}
	for id in DataTables.table("res://data/magic/token_list_names.csv"):
		var el := String(DataTables.row("res://data/magic/token_list_names.csv", id).get("element", "")).to_lower()
		if el != "":
			out[el] = true
	return out

static func _is_int(v) -> bool:
	return typeof(v) == TYPE_INT or (typeof(v) == TYPE_FLOAT and is_equal_approx(v, roundf(v)) and absf(v) < 9.0e15)

static func _tokens_error(tokens) -> String:
	if not (tokens is Array):
		return "bad tokens"
	if tokens.size() > TOKENS:
		return "bad tokens"
	var known: Dictionary = known_token_elements()
	var roster: Dictionary = DataTables.table("res://data/stats/characters.csv")
	for e in tokens:
		if not (e is Dictionary):
			return "bad tokens"
		for k in ["element", "tier", "charge", "cracked", "gray", "socket"]:
			if not e.has(k):
				return "bad tokens"
		# QC-057 / bible 12f9ee20 L4498: typeof every field before any
		# String() or other coercion, so a non-string value is an SG-19
		# bad file and cannot abort the loader into a false "ok".
		if typeof(e.get("element", null)) != TYPE_STRING:
			return "bad tokens"
		var el := String(e["element"]).to_lower()
		if el == "" or not known.has(el) or String(e["element"]) != el:
			return "bad tokens"
		if not _is_int(e.get("tier", null)):
			return "bad tokens"
		var tier := int(e["tier"])
		if tier < 0 or tier > 5:
			return "bad tokens"
		if not _is_int(e.get("charge", null)) or int(e["charge"]) < 0:
			return "bad tokens"
		if typeof(e.get("cracked", null)) != TYPE_BOOL or typeof(e.get("gray", null)) != TYPE_BOOL:
			return "bad tokens"
		var sock = e.get("socket", "missing")
		if sock != null:
			if typeof(sock) != TYPE_STRING or String(sock) == "" or not roster.has(String(sock)):
				return "bad tokens"
	return ""

static func _key_items_error(items) -> String:
	if not (items is Array):
		return "bad key_items"
	# bible f26dc89d L4500 (unchanged from c76491c4): in M1, key_items must
	# be exactly []. A non-empty list is an SG-19 bad file, because an id
	# with no catalog is unknown. Lifted when the catalog lands in M2.
	if not items.is_empty():
		return "bad key_items"
	return ""

## SG-36: every writer always emits a gear key for each party member and a
## present guest. Missing or non-dict gear becomes {}. Existing gear (including
## {}) is kept exactly. Starting gear is never substituted here.
## An empty guest slot ({}) stays empty and does not gain a gear key.
static func ensure_written_gear(body: Dictionary) -> void:
	if body.get("party") is Array:
		for m in body.party:
			if m is Dictionary:
				ensure_member_gear(m)
	var guest = body.get("guest", null)
	if guest is Dictionary and String(guest.get("id", "")) != "":
		ensure_member_gear(guest)

static func ensure_member_gear(m: Dictionary) -> void:
	if m.has("gear") and m.gear is Dictionary:
		return
	m["gear"] = {}

static func _member_hp_error(m: Dictionary, roster: Dictionary) -> String:
	var cid := String(m.get("id", ""))
	if cid == "" or not roster.has(cid):
		return "unknown character"
	var hp := int(m.get("hp", 0))
	var mx := PartyStats.max_hp(m)
	if hp < 0 or hp > mx:
		return "bad hp"
	return ""

