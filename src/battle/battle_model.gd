## Placeholder M1-17 battle (first playable): Edric alone vs one formation (the Bell Warden).
## Formulas are Pass 12 §2 (physical party/enemy, % defense, hit%, crit, variance, turn order);
## the Warden's glow/TOLL is Pass 8 §1 / Pass 12 §5. Gaps are data PLACEHOLDERs
## (data/battle/battle_rules.csv) and listed in docs/conflicts.md. Commands: FIGHT and ITEM
## (DRAUGHT); RUN is greyed with RUN% 0 against bosses/scripted fights (C4). Integer math, one
## seeded RNG (Pass 11 §7). Headless; the view only draws it.
class_name BattleModel
extends RefCounted

const RULES := "res://data/battle/battle_rules.csv"
const ENEMIES := "res://data/stats/enemies.csv"
const FORMATIONS := "res://data/stats/formations.csv"

enum Result { NONE, WIN, LOSE }

var rng: Pcg32
var party: Dictionary          # {id, level, gear, hp, max_hp, asleep}
var enemy: Dictionary          # enemies.csv row + {hp, max_hp, glowing}
var formation := ""
var scripted := false
var round_no := 0
var draughts := 0
var result := Result.NONE
var log: Array = []            # [{who, what, value}] per action (view shows numbers only)
var glow_cancelled := false

static func r(id: String) -> int:
	return DataTables.int_of(RULES, id)

func _init(formation_id: String, rng_in: Pcg32, level: int = -1) -> void:
	rng = rng_in
	formation = formation_id
	var f := DataTables.row(FORMATIONS, formation_id)
	scripted = String(f.scripted) == "1"
	var eid := String(f.members).split(" ")[0]
	enemy = DataTables.row(ENEMIES, eid).duplicate()
	enemy.hp = int(enemy.hp)
	enemy.max_hp = enemy.hp
	enemy.glowing = false
	var lv := level if level > 0 else r("WARDEN_PARTY_LEVEL")
	var start := "res://data/stats/start.csv"
	party = {"id": "EDRIC", "level": lv, "gear": {
		"weapon": DataTables.row(start, "EDRIC_WEAPON").value,
		"armor": DataTables.row(start, "EDRIC_ARMOR").value,
		"helm": DataTables.row(start, "EDRIC_HELM").value}}
	party.max_hp = PartyStats.max_hp(party)
	party.hp = party.max_hp
	party.asleep = 0
	draughts = r("DEV_START_DRAUGHTS")

func is_boss() -> bool:
	return String(enemy.boss) == "1"

## Command availability (C3/C4): RUN greyed against bosses and in scripted fights.
func commands() -> Array:
	return [
		{"id": "FIGHT", "enabled": true},
		{"id": "ITEM", "enabled": draughts > 0},
		{"id": "RUN", "enabled": not (is_boss() or scripted)},
	]

func run_pct() -> int:
	if is_boss() or scripted:
		return 0
	var a := PartyStats.stat(party.id, party.level, "agi")
	return clampi(50 + 2 * (a - int(enemy.agi)), 10, 95)

func _rand_incl(lo: int, hi: int) -> int:
	return lo + rng.next_below(hi - lo + 1)

func _variance(v: int) -> int:
	return v * _rand_incl(r("VARIANCE_MIN"), r("VARIANCE_MAX")) / 100

func _hit_pct(att_agi: int, def_agi: int) -> int:
	return clampi(r("HIT_BASE") + (att_agi - def_agi) / 2, r("HIT_MIN"), r("HIT_MAX"))

func _finish_dmg(base: int, def: int, can_crit: bool, luck: int) -> int:
	var d := base * 100 / (100 + def)
	# element step: physical element is a PLACEHOLDER gap (none = x1)
	if can_crit and rng.next_below(100) < r("CRIT_BASE_PCT") + luck / 10:
		d = d * r("CRIT_MULT_PCT") / 100
	d = _variance(d)
	return clampi(maxi(d, 1), 1, r("DAMAGE_CAP"))

## Party FIGHT: base = (WeaponAtk + Str) * (Lv + Str) / 16 (Pass 12 §2).
func party_attack_damage() -> int:
	var s := PartyStats.stat(party.id, party.level, "str")
	var base := (PartyStats.weapon_atk(party) + s) * (int(party.level) + s) / 16
	return _finish_dmg(base, int(enemy.def), true, PartyStats.stat(party.id, party.level, "luck"))

## Enemy strike: base = Atk * (Lv + Atk) / 8 (Pass 12 §2).
func enemy_attack_damage() -> int:
	var atk := int(enemy.atk)
	var base := atk * (int(enemy.lv) + atk) / 8
	return _finish_dmg(base, PartyStats.def(party), r("ENEMY_CAN_CRIT") == 1, 0)

## One round with the party's command ("FIGHT" | "ITEM"). Turn order: Agi + rand(0..Agi/4),
## ties to the party (Pass 12 §2).
func play_round(cmd: String) -> Result:
	if result != Result.NONE:
		return result
	round_no += 1
	log = []
	var pa := PartyStats.stat(party.id, party.level, "agi")
	var ea := int(enemy.agi)
	var ps := pa + _rand_incl(0, pa / 4)
	var es := ea + _rand_incl(0, ea / 4)
	var order := ["party", "enemy"] if ps >= es else ["enemy", "party"]
	for who in order:
		if who == "party":
			_party_act(cmd)
		else:
			_enemy_act()
		if enemy.hp <= 0:
			result = Result.WIN
			return result
		if party.hp <= 0:
			result = Result.LOSE
			return result
	return result

func _party_act(cmd: String) -> void:
	if party.asleep > 0:
		party.asleep -= 1
		log.append({"who": "EDRIC", "what": "asleep", "value": 0})
		return
	if cmd == "ITEM" and draughts > 0:
		draughts -= 1
		var h := mini(r("DRAUGHT_HEAL"), int(party.max_hp) - int(party.hp))
		party.hp += h
		log.append({"who": "EDRIC", "what": "heal", "value": h})
		return
	var pa := PartyStats.stat(party.id, party.level, "agi")
	if rng.next_below(100) >= _hit_pct(pa, int(enemy.agi)):
		log.append({"who": "EDRIC", "what": "miss", "value": 0})
		return
	var d := party_attack_damage()
	enemy.hp = maxi(0, int(enemy.hp) - d)
	if enemy.glowing:
		glow_cancelled = true            # any damage while it glows cancels TOLL (Pass 8 §1)
	log.append({"who": "EDRIC", "what": "hit", "value": d})

## Warden: glows on rounds 3, 6, 9..., then TOLL (sleep) the next round unless damaged while
## glowing; otherwise a strike. Other enemies only strike (PLACEHOLDER AI).
func _enemy_act() -> void:
	var warden := String(enemy.id) == "WARDEN"
	if warden and enemy.glowing:
		enemy.glowing = false
		if glow_cancelled:
			glow_cancelled = false
			log.append({"who": "WARDEN", "what": "toll_cancelled", "value": 0})
		else:
			if rng.next_below(100) < r("TOLL_SLEEP_CHANCE_PCT"):
				party.asleep = r("SLEEP_MAX_ROUNDS")
			log.append({"who": "WARDEN", "what": "toll", "value": party.asleep})
			return
	if warden and round_no % r("GLOW_EVERY_N_ROUNDS") == 0:
		enemy.glowing = true
		glow_cancelled = false
		log.append({"who": "WARDEN", "what": "glow", "value": 0})
		if r("GLOW_ROUND_ALSO_STRIKES") == 0:
			return
	if rng.next_below(100) >= _hit_pct(int(enemy.agi), PartyStats.stat(party.id, party.level, "agi")):
		log.append({"who": "WARDEN", "what": "miss", "value": 0})
		return
	var d := enemy_attack_damage()
	party.hp = maxi(0, int(party.hp) - d)
	if party.asleep > 0:
		party.asleep = 0                 # a hit wakes the target (Pass 12 §2)
	log.append({"who": "WARDEN", "what": "hit", "value": d})
