## Menu row text (Pass 11 §6 C2 ruling, decisions log 2026-11-26). 93-glyph set only.
##  Spell: name padded to 8, a space, then cur/max charges  -> "STONE    3/4"
##  Item:  name padded to 8, ":", count right-aligned in 2  -> "DRAUGHT : 9"
## Item stacks cap at 99 (ITEM_STACK_CAP; see CC-07 against Pass 9's 16 x 9).
class_name MenuFormat
extends RefCounted

const R := "res://data/ui/menu_rules.csv"

static func rule(id: String) -> String:
	return String(DataTables.row(R, id).value)

static func spell_row(spell_name: String, cur: int, mx: int) -> String:
	return spell_name.rpad(int(rule("MENU_NAME_PAD"))) + " " + "%d/%d" % [cur, mx]

static func item_row(item_name: String, count: int) -> String:
	var d := int(rule("ITEM_COUNT_DIGITS"))
	return item_name.rpad(int(rule("MENU_NAME_PAD"))) + ":" + str(clampi(count, 0, stack_cap())).lpad(d)

## Shop row (M1-13 ruling 2026-11-26 12:08 PT): name padded to MENU_NAME_PAD, then the price
## right-aligned with a G -> "DRAUGHT   25G" (13 chars at a 2-digit price).
static func shop_row(item_name: String, price: int) -> String:
	return item_name.rpad(int(rule("MENU_NAME_PAD"))) + ("%dG" % price).lpad(5)

## Shop buy limit: the locked bag cap is 16 kinds x 9 (Pass 9 §2). The 99 below is the C2
## display cap only (CC-07); a shop never grants a 10th copy.
static func shop_stack_cap() -> int:
	return int(rule("SHOP_STACK_CAP"))

static func stack_cap() -> int:
	return int(rule("ITEM_STACK_CAP"))

## Add to a stack, capped. Returns the new count (excess is not kept).
static func add_to_stack(count: int, add: int) -> int:
	return clampi(count + add, 0, stack_cap())

## C3: field-only items (Pass 9 effect text "Field only") show greyed in battle, never hidden.
static func item_usable_in_battle(item_id: String) -> bool:
	return not String(DataTables.row("res://data/items/items.csv", item_id).effect).begins_with("Field only")

## Battle ITEM list: every carried item is listed; field-only ones are disabled (greyed).
static func battle_item_entries(items: Array) -> Array:
	var out := []
	for it in items:
		var id := String(it[0])
		out.append({"id": id, "text": item_row(String(DataTables.row("res://data/items/items.csv", id).name), int(it[1])),
			"enabled": item_usable_in_battle(id)})
	return out

## SG-39 (bible 12f9ee20 L4497): every menu opens on the first live row from the top.
## `enabled` is a list of bools, or of dictionaries with an "enabled" key.
static func first_live_row(enabled: Array) -> int:
	for i in enabled.size():
		var v = enabled[i]
		var live := bool(v.get("enabled", false)) if v is Dictionary else bool(v)
		if live:
			return i
	return 0

