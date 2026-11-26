## Placeholder M1-17 battle (first playable): Edric alone vs one formation (the Bell Warden).
## Formulas are Pass 12 §2 (physical party/enemy, % defense, hit%, crit, variance, turn order)
## with the SL conflicts rulings (decisions log L4362): crit in permille, x3/2 at special step 3;
## enemies never crit; plain attacks non-elemental; Warden pattern (5). All values are data
## (data/battle/battle_rules.csv); gaps are PLACEHOLDERs listed in docs/conflicts.md. Commands: FIGHT and ITEM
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
var log: Array = []            # [{who, what, value, crit}] per action (BattleText words them)
var glow_cancelled := false    # last TOLL round: Edric's damage broke the toll
var toll_round := false        # this round is the one after the glow (Warden acts last)
var _dealt_this_round := false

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

## crit_permille = 50 + Luck + 10 x gear crit% (L4362 (1)); Lv 3 Edric = 57.
static func crit_permille(member: Dictionary) -> int:
	return r("CRIT_BASE_PERMILLE") + r("CRIT_PERMILLE_PER_LUCK") * PartyStats.stat(member.id, member.level, "luck") \
		+ r("CRIT_PERMILLE_PER_GEAR_PCT") * PartyStats.gear_crit_pct(member)

## A crit lands when rand(0..999) < permille. No roll at all for 0 (enemies), so their RNG
## use is unchanged by the crit rule.
func roll_crit(permille: int) -> bool:
	return permille > 0 and rng.next_below(r("CRIT_ROLL")) < permille

var last_crit := false

## floor(dmg x 3 / 2) (L4362 (1)).
static func crit_damage(d: int) -> int:
	return d * r("CRIT_MULT_NUM") / r("CRIT_MULT_DEN")

## Pass 12 §2 order: defense -> element (plain attacks non-elemental: x1, L4362 (6)) ->
## special multipliers, crit is step 3: floor(dmg x 3 / 2) -> variance -> floor 1, cap.
func _finish_dmg(base: int, def: int, permille: int) -> int:
	var d := base * 100 / (100 + def)
	last_crit = roll_crit(permille)
	if last_crit:
		d = crit_damage(d)
	d = _variance(d)
	return clampi(maxi(d, 1), 1, r("DAMAGE_CAP"))

## Party FIGHT: base = (WeaponAtk + Str) * (Lv + Str) / 16 (Pass 12 §2).
func party_attack_damage() -> int:
	var s := PartyStats.stat(party.id, party.level, "str")
	var base := (PartyStats.weapon_atk(party) + s) * (int(party.level) + s) / 16
	return _finish_dmg(base, int(enemy.def), crit_permille(party))

## Enemy strike: base = Atk * (Lv + Atk) / 8 (Pass 12 §2). Enemies never crit (ENEMY_CAN_CRIT 0)
## unless a skill says so (none in M1).
func enemy_attack_damage() -> int:
	var atk := int(enemy.atk)
	var base := atk * (int(enemy.lv) + atk) / 8
	assert(r("ENEMY_CAN_CRIT") == 0, "no enemy crit rule exists outside skills")
	return _finish_dmg(base, PartyStats.def(party), 0)

## One round with the party's command ("FIGHT" | "ITEM"). Turn order: Agi + rand(0..Agi/4),
## ties to the party (Pass 12 §2).
func play_round(cmd: String) -> Result:
	if result != Result.NONE:
		return result
	round_no += 1
	log = []
	_dealt_this_round = false
	toll_round = String(enemy.id) == "WARDEN" and bool(enemy.glowing)
	var pa := PartyStats.stat(party.id, party.level, "agi")
	var ea := int(enemy.agi)
	var ps := pa + _rand_incl(0, pa / 4)
	var es := ea + _rand_incl(0, ea / 4)
	var order := ["party", "enemy"] if ps >= es else ["enemy", "party"]
	if toll_round and r("TOLL_ROUND_WARDEN_ACTS_LAST") == 1:
		order = ["party", "enemy"]           # L4362 (5): the round after the glow it acts last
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
		if party.asleep == 0:
			log.append({"who": "EDRIC", "what": "awake", "value": 0})
		return
	if cmd == "ITEM" and draughts > 0:
		draughts -= 1
		var h := mini(r("DRAUGHT_HEAL"), int(party.max_hp) - int(party.hp))
		party.hp += h
		log.append({"who": "EDRIC", "what": "heal", "value": h, "item": "DRAUGHT"})
		return
	var pa := PartyStats.stat(party.id, party.level, "agi")
	if rng.next_below(100) >= _hit_pct(pa, int(enemy.agi)):
		log.append({"who": "EDRIC", "what": "miss", "value": 0})
		return
	var d := party_attack_damage()
	enemy.hp = maxi(0, int(enemy.hp) - d)
	_dealt_this_round = _dealt_this_round or d > 0
	log.append({"who": "EDRIC", "what": "hit", "value": d, "crit": last_crit})

## Warden (Pass 8 §1, Pass 12 §5, SL ruling L4362 (5)): on rounds 3, 6, 9... the glow is its
## whole action. The next round it acts last: if Edric dealt any damage that round the toll
## breaks and it loses its turn; else TOLL (a spell: no hit roll, 0 damage, sleep at
## TOLL_SLEEP_CHANCE_PCT for SLEEP_MAX_ROUNDS; a hit wakes). Other rounds: a plain attack.
## Other enemies only strike (PLACEHOLDER AI).
func _enemy_act() -> void:
	var warden := String(enemy.id) == "WARDEN"
	if warden and toll_round and enemy.glowing:
		enemy.glowing = false
		glow_cancelled = _dealt_this_round
		if glow_cancelled:
			log.append({"who": "WARDEN", "what": "toll_cancelled", "value": 0})
			return
		_toll()
		return
	if warden and round_no % r("GLOW_EVERY_N_ROUNDS") == 0:
		enemy.glowing = true
		glow_cancelled = false
		log.append({"who": "WARDEN", "what": "glow", "value": 0})
		if r("GLOW_ROUND_ALSO_STRIKES") == 0:
			return
	_enemy_strike()

func _toll() -> void:
	if r("TOLL_CAN_MISS") != 0 and rng.next_below(100) >= _hit_pct(int(enemy.agi), PartyStats.stat(party.id, party.level, "agi")):
		log.append({"who": "WARDEN", "what": "toll_miss", "value": 0})
		return
	party.hp = maxi(0, int(party.hp) - r("TOLL_DAMAGE"))
	var chance := r("TOLL_SLEEP_CHANCE_PCT")
	var slept := chance >= 100 or rng.next_below(100) < chance
	log.append({"who": "WARDEN", "what": "toll", "value": 0})
	if slept:
		party.asleep = r("SLEEP_MAX_ROUNDS")
		log.append({"who": "EDRIC", "what": "fell_asleep", "value": party.asleep})

func _enemy_strike() -> void:
	if rng.next_below(100) >= _hit_pct(int(enemy.agi), PartyStats.stat(party.id, party.level, "agi")):
		log.append({"who": String(enemy.id), "what": "miss", "value": 0})
		return
	var d := enemy_attack_damage()
	party.hp = maxi(0, int(party.hp) - d)
	log.append({"who": String(enemy.id), "what": "hit", "value": d, "crit": last_crit})
	if party.asleep > 0 and d > 0:
		party.asleep = 0                 # a hit wakes the target (Pass 12 §2, L4362 (5))
		log.append({"who": "EDRIC", "what": "awake", "value": 0})
