## Battle message wording (SL ruling L4362 (2), M1 set). Every word comes from
## data/battle/battle_messages.csv; names come from characters.csv / enemies.csv / items.csv.
## A message box has at most 2 lines of 16 characters or fewer: line 1 the actor, line 2 the
## command or skill (EDRIC / ATTACK, WARDEN / TOLL). Damage numbers pop as before; a miss pops
## MISS. One-line boxes: THE BELL GLOWS. / THE TOLL BREAKS.
class_name BattleText
extends RefCounted

const MSG := "res://data/battle/battle_messages.csv"
const MAX_CHARS := 16
const MAX_LINES := 2

static func msg(id: String, n: int = -1) -> String:
	var t := String(DataTables.row(MSG, id).text)
	return t.replace("{N}", str(n)) if n >= 0 else t

static func actor(who: String, hero: String = "") -> String:
	if who == "EDRIC":
		return hero if hero != "" else String(DataTables.row("res://data/stats/characters.csv", "EDRIC").name)
	return String(DataTables.row("res://data/stats/enemies.csv", who).name)

## Message box lines for one log entry.
static func box_for(e: Dictionary, hero: String = "") -> PackedStringArray:
	var a := actor(String(e.who), hero)
	match String(e.what):
		"hit", "miss":
			return PackedStringArray([a, msg("CMD_FIGHT")])
		"heal":
			return PackedStringArray([a, String(DataTables.row("res://data/items/items.csv", String(e.get("item", "DRAUGHT"))).name)])
		"asleep", "fell_asleep":
			return PackedStringArray([a, msg("STATUS_ASLEEP")])
		"awake":
			return PackedStringArray([a, msg("STATUS_AWAKE")])
		"glow":
			return PackedStringArray([msg("TELL_BELL_GLOWS")])
		"toll_cancelled":
			return PackedStringArray([msg("TOLL_BREAKS")])
		"toll", "toll_miss":
			return PackedStringArray([a, msg("SKILL_TOLL")])
	return PackedStringArray()

## Popped over the target: damage/heal number, MISS, or "".
static func pop_for(e: Dictionary) -> String:
	match String(e.what):
		"hit":
			return str(int(e.value)) if int(e.value) > 0 else ""
		"heal":
			return str(int(e.value))
		"miss", "toll_miss":
			return msg("POP_MISS")
	return ""

## Victory boxes in order: VICTORY, then XP and GELD from the enemy's data row.
static func victory_boxes(enemy: Dictionary) -> Array:
	return [PackedStringArray([msg("VICTORY")]),
		PackedStringArray([msg("VICTORY_XP", int(enemy.xp)), msg("VICTORY_GELD", int(enemy.geld))])]

## Game-over menu labels (Pass 11 §5, locked; strings_en.csv SYS_WIPE_*).
static func game_over_options() -> PackedStringArray:
	var out := PackedStringArray()
	for k in ["SYS_WIPE_WAKE_AT_CHECKPOINT", "SYS_WIPE_LOAD_SAVE"]:
		out.append(String(DataTables.row("res://data/text/strings_en.csv", k).text))
	return out
