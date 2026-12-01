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
		"items": [],            # [[item_id, count]] (16 kinds x 9)
		"gear_bag": [],         # [gear_id] (24)
		"key_items": [],        # [key_id]
		"tokens": tokens,       # [{id, element, tier, charge, cracked, gray}] (<= 12)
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
