## Party stats from data (Pass 12 §1, Pass 6 §1). Integer math only (Pass 11 §7).
class_name PartyStats
extends RefCounted

const CH := "res://data/stats/characters.csv"
const GEAR := "res://data/items/gear.csv"

## Pass 12 §1 growth: hp = base + gain*n + n^2 / k ; stat = base + rate10*n/10 (n = Lv - 1).
static func stat(id: String, lv: int, s: String) -> int:
	var c := DataTables.row(CH, id)
	var n := lv - 1
	if s == "hp":
		return int(c.hp_base) + int(c.hp_gain) * n + (n * n) / int(c.hp_k)
	return int(c[s + "_base"]) + (int(c[s + "_rate10"]) * n) / 10

static func max_hp(member: Dictionary) -> int:
	return stat(String(member.id), int(member.level), "hp")

static func _gear(member: Dictionary, slot: String, col: String) -> int:
	var g: Dictionary = member.get("gear", {})
	var gid := String(g.get(slot, ""))
	if gid == "" or gid == "none":
		return 0
	return DataTables.int_of(GEAR, gid, col)

## Def = armor + helm + floor(Vit/2); MDef = floor(Vit/2) + floor(Mag/4) + gear MDef (Pass 12 §1).
static func def(member: Dictionary) -> int:
	return _gear(member, "armor", "def") + _gear(member, "helm", "def") + stat(member.id, member.level, "vit") / 2

static func mdef(member: Dictionary) -> int:
	return stat(member.id, member.level, "vit") / 2 + stat(member.id, member.level, "mag") / 4

## Gear crit% (Pass 9 gear "effect" text, e.g. "Crit +10%" or "Fire, crit +10%"), summed over
## weapon, armor and helm. IRONSWD/LEATHER/HOOD list none -> 0.
static func gear_crit_pct(member: Dictionary) -> int:
	var total := 0
	var g: Dictionary = member.get("gear", {})
	for slot in ["weapon", "armor", "helm"]:
		var gid := String(g.get(slot, ""))
		if gid != "" and gid != "none":
			total += crit_pct_in(String(DataTables.row(GEAR, gid).get("effect", "")))
	return total

static func crit_pct_in(effect: String) -> int:
	var m := RegEx.create_from_string("(?i)crit \\+(\\d+)%").search(effect)
	return int(m.get_string(1)) if m else 0

static func weapon_atk(member: Dictionary) -> int:
	return _gear(member, "weapon", "atk")

## Innate charges for a spell level (Pass 6 §1): 2 on unlock, +1 every 4 levels, cap 9.
static func charges(lv: int, spell_level: int) -> int:
	var unlock := DataTables.int_of("res://data/magic/spell_power.csv", "SL%d" % spell_level, "unlock_lv")
	if lv < unlock:
		return 0
	var m := "res://data/magic/magic_rules.csv"
	return mini(DataTables.int_of(m, "CHARGES_CAP", "value"),
		DataTables.int_of(m, "CHARGES_ON_UNLOCK", "value") + (lv - unlock) / DataTables.int_of(m, "CHARGES_PLUS_EVERY_LV", "value"))

## Pass 11 §5 A-01: HP floor = ceil(max * pct / 100) in integer math.
static func hp_floor(max_hp_v: int, pct: int) -> int:
	return (max_hp_v * pct + 99) / 100

const XP := "res://data/stats/xp_curve.csv"

## M1 starting total (SG-12 / L4423): the Lv 3 threshold, 75.
static func starting_xp() -> int:
	return DataTables.int_of(XP, "M1_STARTING_XP")

## M1 has no level gain (SG-12 / L4423). 0 = the level-up check is off.
static func m1_level_up() -> bool:
	return DataTables.int_of(XP, "M1_LEVEL_UP") != 0

static func total_for_level(lv: int) -> int:
	if lv <= 1:
		return 0
	var id := "TOTAL_L%d" % lv
	if DataTables.table(XP).has(id):
		return DataTables.int_of(XP, id)
	var m := DataTables.int_of(XP, "XP_NEXT_MULT")
	var total := 0
	for l in range(1, lv):
		total += m * l * l
	return total

static func level_for_total(xp: int) -> int:
	var cap := DataTables.int_of(XP, "LEVEL_CAP")
	var lv := 1
	while lv < cap and xp >= total_for_level(lv + 1):
		lv += 1
	return lv
