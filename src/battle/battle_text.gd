## Battle message wording (SL L4362 (2), L4368, L4370; bible abfd562a / be96b31b).
## Every word comes from data/battle/battle_messages.csv; names come from characters.csv /
## enemies.csv / items.csv. A message box has at most 2 lines of 16 characters or fewer:
## line 1 the speaker name, line 2 the command, skill, or speech (EDRIC / ATTACK, EDRIC /
## DRAUGHT, WARDEN / TOLL, OTTILIE / Hit the silence!). Mid-fight speech uses this box with
## no portrait. SYSTEM tutorial boxes stay in the modal 28x3 text box, also with no portrait.
## Portrait dialogue is field-only. The Warden stays at (48,64); there is no Warden-vs-portrait
## overlap check. Damage numbers pop as before; a miss pops MISS. One-line boxes:
## THE BELL GLOWS. / THE TOLL BREAKS.
class_name BattleText
extends RefCounted

const MSG := "res://data/battle/battle_messages.csv"
const MAX_CHARS := 16
const MAX_LINES := 2
const SPEECH_OTTILIE_SILENCE := "SPEECH_OTTILIE_SILENCE"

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
		"stone":
			return PackedStringArray([a, msg("CMD_STONE")])
		"brace":
			return PackedStringArray([a, msg("CMD_BRACE")])
		"heal":
			return PackedStringArray([a, msg("CMD_ITEM")])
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
		"hit", "stone":
			return str(int(e.value)) if int(e.value) > 0 else ""
		"heal":
			return str(int(e.value))
		"miss", "toll_miss":
			return msg("POP_MISS")
	return ""

## Victory boxes in order: VICTORY, then the formation's full XP and GELD (Brad C1, Pass 12 §3).
static func victory_boxes(enemy: Dictionary) -> Array:
	return [PackedStringArray([msg("VICTORY")]),
		PackedStringArray([msg("VICTORY_XP", int(enemy.xp)), msg("VICTORY_GELD", int(enemy.geld))])]

static func victory_boxes_for(m: BattleModel) -> Array:
	return [PackedStringArray([msg("VICTORY")]),
		PackedStringArray([msg("VICTORY_XP", m.formation_xp()), msg("VICTORY_GELD", m.formation_geld())])]

## Game-over menu labels (Pass 11 §5, locked; strings_en.csv SYS_WIPE_*).
static func game_over_options() -> PackedStringArray:
	var out := PackedStringArray()
	for k in ["SYS_WIPE_WAKE_AT_CHECKPOINT", "SYS_WIPE_LOAD_SAVE"]:
		out.append(String(DataTables.row("res://data/text/strings_en.csv", k).text))
	return out


## Mid-fight speech: speaker name on line 1, the data line (16 chars or fewer) on line 2.
static func speech_box(speaker: String, id: String) -> PackedStringArray:
	return PackedStringArray([speaker, msg(id)])


## A battle box/message row carries a portrait if any portrait* column is on (not empty/0/false).
static func row_carries_portrait(row: Dictionary) -> bool:
	for k in row.keys():
		var name := String(k).to_lower()
		if name != "portrait" and not name.begins_with("portrait_"):
			continue
		var v := String(row[k]).strip_edges().to_lower()
		if v != "" and v != "0" and v != "false" and v != "no" and v != "none" and v != "off":
			return true
	return false


static func is_battle_message_table(path: String) -> bool:
	return path.replace("res://", "").ends_with("data/battle/battle_messages.csv")


## strings_en scenes that play during a fight (SYSTEM 28x3 tutorials included). Field
## scenes such as ch1_grain_wagon, ch1_warden_pre and ch1_warden_after are not in-battle.
static func is_in_battle_strings(row: Dictionary) -> bool:
	var scene := String(row.get("scene", "")).to_lower()
	if scene == "ch1_tutorial" or scene == "ch1_tutorial_ko" or scene == "ch1_warden_tell":
		return true
	return scene.begins_with("battle") or "_battle" in scene


static func is_system_speaker(row: Dictionary) -> bool:
	return String(row.get("speaker", "")).to_upper() == "SYSTEM"


## True for a battle_messages row or a strings_en row shown mid-fight.
static func is_battle_box(path: String, row: Dictionary) -> bool:
	return is_battle_message_table(path) or (path.contains("strings_en") and is_in_battle_strings(row))


## One error string if this battle box/message row carries a portrait; else "".
static func portrait_error_of(path: String, row: Dictionary) -> String:
	if not is_battle_box(path, row) or not row_carries_portrait(row):
		return ""
	var id := String(row.get("id", row.get("key", "?")))
	var line := int(row.get("_line", 0))
	return "%s:%d [%s] battle box must not carry a portrait (L4368)" % [path, line, id]


static func _row_id(path: String, row: Dictionary) -> String:
	return "%s:%d [%s]" % [path, int(row.get("_line", 0)), String(row.get("id", row.get("key", "?")))]


## CI: no portraits on any battle box; battle speech is speaker + <=16; SYSTEM 28x3 stays
## allowed mid-fight with no portrait; character speech must not live in the battle 28x3 box.
static func battle_text_errors() -> PackedStringArray:
	var errs := PackedStringArray()
	var msg_path := MSG
	var str_path := "res://data/text/strings_en.csv"
	var ottilie := ""
	for r in CsvTable.load_file(msg_path).rows:
		var e := portrait_error_of(msg_path, r)
		if e != "":
			errs.append(e)
		var text := String(r.get("text", "")).replace("{N}", "9999")
		if text.length() > MAX_CHARS:
			errs.append("%s text '%s' over %d (L4370)" % [_row_id(msg_path, r), text, MAX_CHARS])
		if "Hit between" in text or "the tolls!" in text:
			errs.append("%s stale Ottilie line (use Hit the silence!, L4370 / L4371)" % _row_id(msg_path, r))
		if String(r.get("id", "")) == SPEECH_OTTILIE_SILENCE:
			ottilie = text
	if ottilie == "":
		errs.append("%s missing %s (OTTILIE / Hit the silence!, L4370; pending Brad veto)" % [msg_path, SPEECH_OTTILIE_SILENCE])
	elif ottilie != "Hit the silence!":
		errs.append("%s [%s] must be 'Hit the silence!' (16 chars, L4370)" % [msg_path, SPEECH_OTTILIE_SILENCE])
	elif ottilie.length() != MAX_CHARS:
		errs.append("%s [%s] is %d chars, need %d" % [msg_path, SPEECH_OTTILIE_SILENCE, ottilie.length(), MAX_CHARS])
	for r in CsvTable.load_file(str_path).rows:
		var e2 := portrait_error_of(str_path, r)
		if e2 != "":
			errs.append(e2)
		if not is_in_battle_strings(r):
			continue
		if is_system_speaker(r):
			continue
		errs.append("%s character speech must use the battle message box (speaker + <=16), not the 28x3 box (L4370)" % _row_id(str_path, r))
	for r in CsvTable.load_file(str_path).rows:
		var body := String(r.get("text", ""))
		if "Rats in the grain sacks." not in body:
			continue
		if is_in_battle_strings(r):
			errs.append("%s Tobin's grain-sacks line must be a field box, not in battle (L4370)" % _row_id(str_path, r))
	return errs


## Portrait-only slice of battle_text_errors (kept for unit tests).
static func portrait_errors() -> PackedStringArray:
	var errs := PackedStringArray()
	for e in battle_text_errors():
		if "must not carry a portrait" in e:
			errs.append(e)
	return errs
