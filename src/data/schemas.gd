## Data-format schemas (owned by Code Lead; VALUES owned by Story Lead).
## Every table: a key column + `status` + `source`. M0 skeleton: only key columns
## are fixed; value columns are added when a section is transcribed from the bible.
## See docs/data-format.md.
class_name Schemas
extends RefCounted

const STATUS_VALUES := ["BIBLE", "PLACEHOLDER"]
## BIBLE source must cite a line: "L123" or "Pass8 L2848" etc.
const BIBLE_SOURCE_RE := "(^|\\s)L\\d+"
## PLACEHOLDER source: "none" or "Pass12-PROPOSED L123".
const PLACEHOLDER_SOURCE_RE := "^(none|Pass12-PROPOSED L\\d+(-\\d+)?)$"

const TABLES := {
	"res://data/stats/characters.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/stats/growth.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/stats/xp_curve.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/stats/enemies.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/stats/formations.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/stats/encounters.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/items/items.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/items/gear.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/items/shops.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/magic/spells.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/magic/tokens.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/magic/combos.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/text/strings_en.csv": {"key": "key", "required": ["key", "speaker", "text", "status", "source"], "text": true},
	"res://data/text/whispers_en.csv": {"key": "key", "required": ["key", "text", "status", "source"], "text": true},
	"res://data/maps/location_order.csv": {"key": "id", "required": ["id", "status", "source"]},
	"res://data/maps/checkpoints.csv": {"key": "id", "required": ["id", "checkpoint", "location", "status", "source"]},
}
