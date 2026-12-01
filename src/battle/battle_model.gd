## M1-17 / M1-32 battle: Edric vs a formation (one or more enemies). The Bell Warden fight
## stays a single enemy; ROAD_TUTORIAL is two DUNERAT. Win when every enemy is down.
## Formulas are Pass 12 §2 (physical party/enemy, % defense, hit%, crit, variance, turn order)
## with the SL conflicts rulings (decisions log L4362): crit in permille, x3/2 at special step 3;
## enemies never crit; plain attacks non-elemental; Warden pattern (5). All values are data
## (data/battle/battle_rules.csv); gaps are PLACEHOLDERs listed in docs/conflicts.md. Commands:
## FIGHT, SPELL (STONE / BRACE, shared Lv 1 pool), CALL (greyed in M1: no companion), ITEM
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
var enemies: Array = []        # enemies.csv rows + {hp, max_hp, glowing, slot} in formation order
var enemy: Dictionary          # enemies[0]; Warden tests and is_boss keep using this
var formation := ""
var tutorial_first_ko := false # true this round after the first KO, if others still stand (Pass 7 §7)
var _ko_count := 0
var scripted := false
var round_no := 0
var draughts := 0
var mp_charges: Array = []     # index 0 = spell level 1, shared pool (Pass 6 §1)
var brace_rounds := 0          # BRACE: Def +30% for this many remaining end-of-round ticks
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
	enemies = []
	for id in String(f.members).split(" ", false):
		if String(id) == "":
			continue
		var row: Dictionary = DataTables.row(ENEMIES, String(id)).duplicate()
		row.hp = int(row.hp)
		row.max_hp = row.hp
		row.glowing = false
		row.slot = enemies.size()
		enemies.append(row)
	enemy = enemies[0] if not enemies.is_empty() else {}
	tutorial_first_ko = false
	_ko_count = 0
	var lv := level if level > 0 else r("WARDEN_PARTY_LEVEL")
	var start := "res://data/stats/start.csv"
	party = {"id": "EDRIC", "level": lv, "gear": {
		"weapon": DataTables.row(start, "EDRIC_WEAPON").value,
		"armor": DataTables.row(start, "EDRIC_ARMOR").value,
		"helm": DataTables.row(start, "EDRIC_HELM").value}}
	party.max_hp = PartyStats.max_hp(party)
	party.hp = party.max_hp
	party.asleep = 0
	# draughts stay 0 unless the caller (PlaySession) copies the shared bag (QC-026 / SG-17)
	mp_charges = []
	var sl := 1
	var table := DataTables.table("res://data/magic/spell_power.csv")
	while table.has("SL%d" % sl):
		mp_charges.append(PartyStats.charges(lv, sl))
		sl += 1
	brace_rounds = 0

func is_boss() -> bool:
	for e in enemies:
		if String(e.boss) == "1":
			return true
	return false

func living_enemies() -> Array:
	var out: Array = []
	for e in enemies:
		if int(e.hp) > 0:
			out.append(e)
	return out

func all_down() -> bool:
	return living_enemies().is_empty()

func first_living_index() -> int:
	for i in enemies.size():
		if int(enemies[i].hp) > 0:
			return i
	return 0

func formation_xp() -> int:
	var n := 0
	for e in enemies:
		n += int(e.xp)
	return n

func formation_geld() -> int:
	var n := 0
	for e in enemies:
		n += int(e.geld)
	return n

func _warden() -> Dictionary:
	for e in enemies:
		if String(e.id) == "WARDEN":
			return e
	return {}

## Command availability (C3/C4): RUN greyed against bosses and in scripted fights.
func commands() -> Array:
	# Five-row column (Pass 11 §6 / screens/battle-spell): FIGHT, SPELL, CALL, ITEM, RUN.
	# CALL is listed but greyed: no companion is in the M1 party (stub, not the CALL system).
	return [
		{"id": "FIGHT", "enabled": true},
		{"id": "SPELL", "enabled": true},
		{"id": "CALL", "enabled": false},
		{"id": "ITEM", "enabled": draughts > 0},
		{"id": "RUN", "enabled": not (is_boss() or scripted)},
	]

func _charge_max(spell_level: int) -> int:
	return PartyStats.charges(int(party.level), spell_level)

func charge_of(spell_level: int) -> int:
	var i := spell_level - 1
	return int(mp_charges[i]) if i >= 0 and i < mp_charges.size() else 0

func _set_charge(spell_level: int, n: int) -> void:
	var i := spell_level - 1
	if i >= 0 and i < mp_charges.size():
		mp_charges[i] = n

## Edric's known innate spells at his current level (M1: STONE and BRACE at Lv 1).
## Test hook (SG-39): when set, spell_entries() returns this list so tests can
## grey earlier rows without changing the live shared charge pool.
var spell_entries_override: Array = []

func spell_entries() -> Array:
	if not spell_entries_override.is_empty():
		return spell_entries_override
	var out := []
	for row in DataTables.table("res://data/magic/spells.csv").values():
		if String(row.owner) != String(party.id):
			continue
		var sl := int(row.spell_level)
		var unlock := DataTables.int_of("res://data/magic/spell_power.csv", "SL%d" % sl, "unlock_lv")
		if int(party.level) < unlock:
			continue
		var cur := charge_of(sl)
		out.append({
			"id": String(row.id),
			"spell_level": sl,
			"element": String(row.element),
			"target": String(row.target),
			"text": MenuFormat.spell_row(String(row.id), cur, _charge_max(sl)),
			"enabled": cur > 0,
		})
	return out

func _magic_rule(id: String) -> int:
	return DataTables.int_of("res://data/magic/magic_rules.csv", id, "value")

func _spell_power(spell_level: int) -> int:
	return DataTables.int_of("res://data/magic/spell_power.csv", "SL%d" % spell_level, "power")

## Pass 12 §2 innate base = floor(P × (Mag + Lv) ÷ 10).
func innate_base(spell_level: int) -> int:
	var mag := PartyStats.stat(party.id, party.level, "mag")
	return _spell_power(spell_level) * (mag + int(party.level)) / 10

func _element_mul(element: String, foe: Dictionary) -> Vector2i:
	var el := element.to_upper()
	if el == "" or el == "NONE":
		return Vector2i(1, 1)
	if String(foe.get("weak", "")).to_upper() == el:
		return Vector2i(2, 1)
	if String(foe.get("resist", "")).to_upper() == el:
		return Vector2i(1, 2)
	return Vector2i(1, 1)

## Defense → element (weak ×2, resist ×0.5, else ×1) → crit → variance → floor 1, cap.
func _finish_magic(base: int, foe: Dictionary, element: String) -> int:
	var d := base * 100 / (100 + int(foe.mdef))
	var mul := _element_mul(element, foe)
	d = d * mul.x / mul.y
	last_crit = roll_crit(crit_permille(party))
	if last_crit:
		d = crit_damage(d)
	d = _variance(d)
	return clampi(maxi(d, 1), 1, r("DAMAGE_CAP"))

func spell_damage(spell_id: String, foe: Dictionary = {}) -> int:
	var row := DataTables.row("res://data/magic/spells.csv", spell_id)
	var t: Dictionary = foe if not foe.is_empty() else enemy
	return _finish_magic(innate_base(int(row.spell_level)), t, String(row.element))

## Pre-variance, pre-crit damage (for tests / the Warden "about 28" check).
func spell_damage_before_variance(spell_id: String, foe: Dictionary = {}) -> int:
	var row := DataTables.row("res://data/magic/spells.csv", spell_id)
	var t: Dictionary = foe if not foe.is_empty() else enemy
	var d := innate_base(int(row.spell_level)) * 100 / (100 + int(t.mdef))
	var mul := _element_mul(String(row.element), t)
	return maxi(d * mul.x / mul.y, 1)

func party_defense() -> int:
	var d := PartyStats.def(party)
	if brace_rounds > 0:
		d = d * (100 + _magic_rule("BRACE_DEF_PCT")) / 100
	return d

func _tick_brace() -> void:
	if brace_rounds > 0:
		brace_rounds -= 1

func run_pct() -> int:
	if is_boss() or scripted:
		return 0
	var a := PartyStats.stat(party.id, party.level, "agi")
	var sum := 0
	for e in enemies:
		sum += int(e.agi)
	var avg := sum / enemies.size() if not enemies.is_empty() else 0
	return clampi(50 + 2 * (a - avg), 10, 95)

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
func party_attack_damage(foe: Dictionary = {}) -> int:
	var t: Dictionary = foe if not foe.is_empty() else enemy
	var s := PartyStats.stat(party.id, party.level, "str")
	var base := (PartyStats.weapon_atk(party) + s) * (int(party.level) + s) / 16
	return _finish_dmg(base, int(t.def), crit_permille(party))

## Enemy strike: base = Atk * (Lv + Atk) / 8 (Pass 12 §2). Enemies never crit (ENEMY_CAN_CRIT 0)
## unless a skill says so (none in M1).
func enemy_attack_damage(foe: Dictionary = {}, power_num: int = 10, power_den: int = 10) -> int:
	var t: Dictionary = foe if not foe.is_empty() else enemy
	var atk := int(t.atk)
	var base := atk * (int(t.lv) + atk) / 8
	base = base * power_num / power_den
	assert(r("ENEMY_CAN_CRIT") == 0, "no enemy crit rule exists outside skills")
	return _finish_dmg(base, party_defense(), 0)

## One round with the party's command ("FIGHT" | "ITEM"). Turn order: Agi + rand(0..Agi/4),
## ties to the party (Pass 12 §2).
func play_round(cmd: String, target: int = 0) -> Result:
	if result != Result.NONE:
		return result
	round_no += 1
	log = []
	_dealt_this_round = false
	tutorial_first_ko = false
	var warden: Dictionary = _warden()
	toll_round = not warden.is_empty() and bool(warden.glowing)
	var pa := PartyStats.stat(party.id, party.level, "agi")
	var actors: Array = []
	var ps := pa + _rand_incl(0, pa / 4)
	actors.append({"who": "party", "speed": ps, "slot": -1, "foe": {}})
	for e in living_enemies():
		var ea := int(e.agi)
		actors.append({"who": "enemy", "speed": ea + _rand_incl(0, ea / 4), "slot": int(e.slot), "foe": e})
	actors.sort_custom(func(a, b):
		if int(a.speed) != int(b.speed):
			return int(a.speed) > int(b.speed)
		if String(a.who) != String(b.who):
			return String(a.who) == "party"
		return int(a.slot) < int(b.slot)
	)
	if toll_round and r("TOLL_ROUND_WARDEN_ACTS_LAST") == 1:
		# L4362 (5): the round after the glow the Warden acts last.
		var rest: Array = []
		var last: Array = []
		for a in actors:
			if String(a.who) == "enemy" and String(a.foe.id) == "WARDEN":
				last.append(a)
			else:
				rest.append(a)
		actors = rest + last
	for a in actors:
		if String(a.who) == "party":
			if int(party.hp) > 0:
				_party_act(cmd, target)
		elif int(a.foe.hp) > 0 and int(party.hp) > 0:
			_enemy_act(a.foe)
		if all_down():
			result = Result.WIN
			_tick_brace()
			return result
		if int(party.hp) <= 0:
			result = Result.LOSE
			_tick_brace()
			return result
	_tick_brace()
	return result

func _resolve_target(target: int) -> Dictionary:
	if target >= 0 and target < enemies.size() and int(enemies[target].hp) > 0:
		return enemies[target]
	var i := first_living_index()
	return enemies[i] if i < enemies.size() else {}

func _note_ko(foe: Dictionary, was_hp: int) -> void:
	if was_hp > 0 and int(foe.hp) <= 0:
		_ko_count += 1
		if _ko_count == 1 and not all_down():
			tutorial_first_ko = true

func _party_act(cmd: String, target: int = 0) -> void:
	if party.asleep > 0:
		party.asleep -= 1
		log.append({"who": "EDRIC", "what": "asleep", "value": 0})
		if party.asleep == 0:
			log.append({"who": "EDRIC", "what": "awake", "value": 0})
		return
	if cmd == "BRACE":
		var sl := int(DataTables.row("res://data/magic/spells.csv", "BRACE").spell_level)
		if charge_of(sl) <= 0:
			return
		_set_charge(sl, charge_of(sl) - 1)
		brace_rounds = _magic_rule("BRACE_ROUNDS")
		log.append({"who": "EDRIC", "what": "brace", "value": _magic_rule("BRACE_DEF_PCT")})
		return
	if cmd == "STONE":
		var sl := int(DataTables.row("res://data/magic/spells.csv", "STONE").spell_level)
		if charge_of(sl) <= 0:
			return
		_set_charge(sl, charge_of(sl) - 1)
		var foe_s: Dictionary = _resolve_target(target)
		if foe_s.is_empty():
			return
		# Spells always hit (Pass 12 §2).
		var ds := spell_damage("STONE", foe_s)
		var was_s := int(foe_s.hp)
		foe_s.hp = maxi(0, was_s - ds)
		_dealt_this_round = _dealt_this_round or ds > 0
		_note_ko(foe_s, was_s)
		log.append({"who": "EDRIC", "what": "stone", "value": ds, "crit": last_crit, "slot": int(foe_s.slot)})
		return
	if cmd == "ITEM" and draughts > 0:
		draughts -= 1
		var h := mini(r("DRAUGHT_HEAL"), int(party.max_hp) - int(party.hp))
		party.hp += h
		log.append({"who": "EDRIC", "what": "heal", "value": h, "item": "DRAUGHT"})
		return
	var foe: Dictionary = _resolve_target(target)
	if foe.is_empty():
		return
	var pa := PartyStats.stat(party.id, party.level, "agi")
	if rng.next_below(100) >= _hit_pct(pa, int(foe.agi)):
		log.append({"who": "EDRIC", "what": "miss", "value": 0, "slot": int(foe.slot)})
		return
	var d := party_attack_damage(foe)
	var was := int(foe.hp)
	foe.hp = maxi(0, was - d)
	_dealt_this_round = _dealt_this_round or d > 0
	_note_ko(foe, was)
	log.append({"who": "EDRIC", "what": "hit", "value": d, "crit": last_crit, "slot": int(foe.slot)})

## Warden (Pass 8 §1, Pass 12 §5, SL ruling L4362 (5)): on rounds 3, 6, 9... the glow is its
## whole action. The next round it acts last: if Edric dealt any damage that round the toll
## breaks and it loses its turn; else TOLL (a spell: no hit roll, 0 damage, sleep at
## TOLL_SLEEP_CHANCE_PCT for SLEEP_MAX_ROUNDS; a hit wakes). Other rounds: a plain attack.
## DUNERAT uses GNAW (2 hits at ×0.6, enemies.csv / Pass 12 §5). Other moves still
## strike once (PLACEHOLDER AI: STING, FILCH, SEAR, PINCER are not wired).
func _enemy_act(foe: Dictionary = {}) -> void:
	if foe.is_empty():
		foe = enemy
	var warden := String(foe.id) == "WARDEN"
	if warden and toll_round and foe.glowing:
		foe.glowing = false
		glow_cancelled = _dealt_this_round
		if glow_cancelled:
			log.append({"who": "WARDEN", "what": "toll_cancelled", "value": 0, "slot": int(foe.slot)})
			return
		_toll(foe)
		return
	if warden and round_no % r("GLOW_EVERY_N_ROUNDS") == 0:
		foe.glowing = true
		glow_cancelled = false
		log.append({"who": "WARDEN", "what": "glow", "value": 0, "slot": int(foe.slot)})
		if r("GLOW_ROUND_ALSO_STRIKES") == 0:
			return
	if String(foe.get("move", "")).begins_with("GNAW"):
		_enemy_strike(foe, 6, 10)
		if int(party.hp) > 0:
			_enemy_strike(foe, 6, 10)
		return
	_enemy_strike(foe)

func _toll(foe: Dictionary = {}) -> void:
	if foe.is_empty():
		foe = enemy
	if r("TOLL_CAN_MISS") != 0 and rng.next_below(100) >= _hit_pct(int(foe.agi), PartyStats.stat(party.id, party.level, "agi")):
		log.append({"who": "WARDEN", "what": "toll_miss", "value": 0, "slot": int(foe.slot)})
		return
	party.hp = maxi(0, int(party.hp) - r("TOLL_DAMAGE"))
	var chance := r("TOLL_SLEEP_CHANCE_PCT")
	var slept := chance >= 100 or rng.next_below(100) < chance
	log.append({"who": "WARDEN", "what": "toll", "value": 0, "slot": int(foe.slot)})
	if slept:
		party.asleep = r("SLEEP_MAX_ROUNDS")
		log.append({"who": "EDRIC", "what": "fell_asleep", "value": party.asleep})

func _enemy_strike(foe: Dictionary = {}, power_num: int = 10, power_den: int = 10) -> void:
	if foe.is_empty():
		foe = enemy
	if rng.next_below(100) >= _hit_pct(int(foe.agi), PartyStats.stat(party.id, party.level, "agi")):
		log.append({"who": String(foe.id), "what": "miss", "value": 0, "slot": int(foe.slot)})
		return
	var d := enemy_attack_damage(foe, power_num, power_den)
	party.hp = maxi(0, int(party.hp) - d)
	log.append({"who": String(foe.id), "what": "hit", "value": d, "crit": last_crit, "slot": int(foe.slot)})
	if party.asleep > 0 and d > 0:
		party.asleep = 0                 # a hit wakes the target (Pass 12 §2, L4362 (5))
		log.append({"who": "EDRIC", "what": "awake", "value": 0})
