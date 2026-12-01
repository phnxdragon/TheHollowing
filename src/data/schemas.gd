## Data-format schemas (owned by Code Lead; VALUES owned by Story Lead).
## Every table: a key column + `status` + `source`; all header columns are required
## (blank = error, no silent defaults). Columns are fixed when a section is transcribed.
## See docs/data-format.md.
class_name Schemas
extends RefCounted

const STATUS_VALUES := ["BIBLE", "PLACEHOLDER"]
## BIBLE source must cite a line: "L123" or "Pass8 L2848" etc.
const BIBLE_SOURCE_RE := "(^|\\s)L\\d+"
## Decisions-log cite: "bible <8- or 32-hex md5> Lnnn" (QC pass 27; bible 12f9ee20 L4497).
## QC-054: \\A...\\z, because Godot RegEx (PCRE2) lets $ match before a final newline.
const BIBLE_CITE_SOURCE_RE := "\\Abible [0-9a-f]{8}([0-9a-f]{24})? L[0-9]+\\z"
## PLACEHOLDER source: "none", "Pass12-PROPOSED L123", or BIBLE_CITE_SOURCE_RE.
const PLACEHOLDER_SOURCE_RE := "\\A(none|Pass12-PROPOSED L\\d+(-\\d+)?|bible [0-9a-f]{8}([0-9a-f]{24})? L[0-9]+)\\z"

const TABLES := {
	"res://data/audio/music_state_flags.csv": {"key": "id", "required": ["id", "cue", "location", "flag", "status", "source"]},
	"res://data/audio/music_rules.csv": {"key": "id", "required": ["id", "cue", "state", "value", "status", "source"]},
	"res://data/audio/music_mods.csv": {"key": "id", "required": ["id", "cue", "mod", "op", "stem", "with", "status", "source"]},
	"res://data/audio/battle_music.csv": {"key": "id", "required": ["id", "formation", "cue", "mods", "status", "source"]},
	"res://data/audio/music_placements.csv": {"key": "id", "required": ["id", "event", "cue", "entry", "op", "status", "source"]},
	"res://data/audio/battle_return_music.csv": {"key": "formation", "required": ["formation", "cue", "status", "source"]},
	"res://data/maps/map_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/maps/map_kinds.csv": {"key": "map", "required": ["map", "kind", "status", "source"]},
	"res://data/audio/jingles.csv": {"key": "event", "required": ["event", "cue", "status", "source"]},
	"res://data/audio/cues.csv": {"key": "id", "required": ["id", "rev", "hash_locked", "status", "source"]},
	"res://data/audio/music_transitions.csv": {"key": "id", "required": ["id", "from", "to", "type", "status", "source"]},
	"res://data/audio/bus_levels.csv": {"key": "id", "required": ["id", "bus", "db", "status", "source"]},
	"res://data/audio/sfx.csv": {"key": "id", "required": ["id", "file", "bus", "loop", "status", "source"]},
	"res://data/audio/location_music.csv": {"key": "id", "required": ["id", "location", "cue", "status", "source"]},
	"res://data/items/gear.csv": {"key": "id", "required": ["id", "name", "slot", "tier", "atk", "hits", "def", "effect", "equip", "price", "status", "source"]},
	"res://data/items/items.csv": {"key": "id", "required": ["id", "name", "price", "effect", "status", "source"]},
	"res://data/items/shops.csv": {"key": "id", "required": ["id", "shop", "item", "lost_at", "status", "source"]},
	"res://data/magic/combos.csv": {"key": "id", "required": ["id", "element_a", "element_b", "battle_line", "status", "source"]},
	"res://data/text/text_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/text/text_defaults.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/text/naming_pages.csv": {"key": "id", "required": ["id", "page", "glyphs", "status", "source"]},
	"res://data/ui/touch_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/ui/battle_party_positions.csv": {"key": "slot", "required": ["slot", "x", "y", "companion_x", "status", "source"]},
	"res://data/art/sprite_sizes.csv": {"key": "id", "required": ["id", "w", "h", "facings", "mirror_right_from_left", "walk_frames", "status", "source"]},
	"res://data/magic/magic_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/magic/spell_power.csv": {"key": "id", "required": ["id", "spell_level", "power", "unlock_lv", "status", "source"]},
	"res://data/magic/spells.csv": {"key": "id", "required": ["id", "owner", "spell_level", "element", "target", "effect", "status", "source"]},
	"res://data/magic/token_tiers.csv": {"key": "id", "required": ["id", "tier", "max_charge", "charge_cost", "power", "all_target", "tunebell_restore", "status", "source"]},
	"res://data/magic/tokens.csv": {"key": "id", "required": ["id", "name", "list_id", "element", "start_tier", "cracked", "t1_spell", "t2_spell", "status", "source"]},
	"res://data/magic/token_list_names.csv": {"key": "id", "required": ["id", "kind", "element", "list_name", "marker_icon", "status", "source"]},
	"res://data/text/target_names.csv": {"key": "id", "required": ["id", "name", "status", "source"]},
	"res://data/maps/checkpoints.csv": {"key": "id", "required": ["id", "checkpoint", "location", "topup_pct", "status", "source"]},
	"res://data/field/field_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/maps/field_maps.csv": {"key": "id", "required": ["id", "file", "location", "status", "source"]},
	"res://data/battle/battle_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/battle/formation_slots.csv": {"key": "id", "required": ["id", "formation", "slot", "member", "x", "y", "w", "h", "status", "source"]},
	"res://data/battle/battle_messages.csv": {"key": "id", "required": ["id", "text", "status", "source"]},
	"res://data/battle/battle_backdrops.csv": {"key": "map", "required": ["map", "status", "source"]},
	"res://data/ui/menu_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/maps/heal_rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/maps/location_order.csv": {"key": "id", "required": ["id", "chapter", "order", "location", "status", "source"]},
	"res://data/stats/characters.csv": {"key": "id", "required": ["id", "name", "element", "role", "hp_base", "hp_gain", "hp_k", "str_base", "str_rate10", "mag_base", "mag_rate10", "vit_base", "vit_rate10", "agi_base", "agi_rate10", "luck_base", "luck_rate10", "status", "source"]},
	"res://data/stats/encounters.csv": {"key": "id", "required": ["id", "map", "rate_256", "grace_steps", "status", "source"]},
	"res://data/stats/enemies.csv": {"key": "id", "required": ["id", "name", "lv", "hp", "atk", "def", "mag", "mdef", "agi", "weak", "resist", "move", "xp", "geld", "drop_item", "drop_pct", "steal_item", "steal_pct", "boss", "status", "source"]},
	"res://data/stats/formations.csv": {"key": "id", "required": ["id", "map", "members", "weight", "scripted", "run_allowed", "status", "source"]},
	"res://data/stats/growth.csv": {"key": "id", "required": ["id", "character", "level", "hp", "str", "mag", "vit", "agi", "luck", "status", "source"]},
	"res://data/stats/inflation.csv": {"key": "id", "required": ["id", "after", "regions_lost", "price_pct", "status", "source"]},
	"res://data/stats/rules.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/stats/start.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/stats/xp_curve.csv": {"key": "id", "required": ["id", "value", "status", "source"]},
	"res://data/text/portraits.csv": {"key": "id", "required": ["id", "speaker_tags", "status", "source"]},
	"res://data/text/strings_en.csv": {"key": "key", "required": ["key", "scene", "beat", "speaker", "portrait", "border", "input", "mode", "speed", "text", "status", "source"], "text": true, "may_be_blank": ["speaker", "text"]},
	"res://data/text/whispers_en.csv": {"key": "key", "required": ["key", "region", "phase", "mimic", "text", "status", "source"], "text": true, "whispers": true},
}
