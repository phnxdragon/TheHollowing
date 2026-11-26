extends TestCase
## Cross-checks on the Pass 12 Ch 1 transcription. These recompute the bible's own
## worked tables from the bible's own formulas; a failure means a transcription error
## or a bible inconsistency (file it, never "fix" a BIBLE value).

const CH := "res://data/stats/characters.csv"
const GR := "res://data/stats/growth.csv"
const XP := "res://data/stats/xp_curve.csv"
const EN := "res://data/stats/enemies.csv"
const RU := "res://data/stats/rules.csv"

func _i(p: String, id: String, c: String = "value") -> int:
	return DataTables.int_of(p, id, c)

## Pass 12 §1: HP(L) = base + gain(L-1) + floor((L-1)^2 / k); stat(L) = base + floor(rate(L-1)).
func test_growth_formula_reproduces_checkpoint_table() -> void:
	for id in DataTables.table(GR):
		var g: Dictionary = DataTables.table(GR)[id]
		var c := DataTables.row(CH, g.character)
		var n := int(g.level) - 1
		eq(int(c.hp_base) + int(c.hp_gain) * n + (n * n) / int(c.hp_k), int(g.hp), "%s hp" % id)
		for s in ["str", "mag", "vit", "agi", "luck"]:
			eq(int(c[s + "_base"]) + (int(c[s + "_rate10"]) * n) / 10, int(g[s]), "%s %s" % [id, s])

## Pass 12 §3: XP to next = 15 x L^2; totals table.
func test_xp_totals() -> void:
	var m := _i(XP, "XP_NEXT_MULT")
	for lv in [2, 3, 4, 5, 10, 15, 20, 25, 32, 40, 45, 50]:
		var total := 0
		for l in range(1, lv):
			total += m * l * l
		eq(total, _i(XP, "TOTAL_L%d" % lv), "reach Lv %d" % lv)

## Pass 12 §3-4: regular XP = Lv^2 + 4, boss 15 Lv^2; geld floor(Lv^2/4) + 3Lv + 2 (RAIDER x2), boss 30 Lv.
func test_enemy_xp_and_geld_follow_formulas() -> void:
	for id in DataTables.table(EN):
		var e: Dictionary = DataTables.table(EN)[id]
		var lv := int(e.lv)
		if e.boss == "1":
			eq(int(e.xp), _i(XP, "BOSS_XP_MULT") * lv * lv, id + " boss xp")
			eq(int(e.geld), _i(RU, "BOSS_GELD_MULT") * lv, id + " boss geld")
		else:
			eq(int(e.xp), lv * lv + _i(XP, "REGULAR_XP_ADD"), id + " xp")
			var g := lv * lv / _i(RU, "REGULAR_GELD_SQ_DIV") + _i(RU, "REGULAR_GELD_LV_MULT") * lv + _i(RU, "REGULAR_GELD_ADD")
			if id == "RAIDER":
				g *= 2
			eq(int(e.geld), g, id + " geld")

## Brad C4 + Pass 9 §8: +10% per region lost, drops inflate too.
func test_inflation_is_ten_percent_per_region() -> void:
	for id in DataTables.table("res://data/stats/inflation.csv"):
		var r: Dictionary = DataTables.table("res://data/stats/inflation.csv")[id]
		eq(int(r.price_pct), 100 + 10 * int(r.regions_lost), id)
	eq(_i(RU, "DROPS_INFLATE"), 1)

func test_formation_weights_sum_100_and_members_exist() -> void:
	var sums := {}
	for id in DataTables.table("res://data/stats/formations.csv"):
		var f: Dictionary = DataTables.table("res://data/stats/formations.csv")[id]
		if f.scripted == "0":
			sums[f.map] = sums.get(f.map, 0) + int(f.weight)
		var members: PackedStringArray = String(f.members).split(" ")
		check(members.size() <= 6, id + " <= 6 (Pass 11 §7)")
		for m in members:
			check(DataTables.table(EN).has(m), "%s member %s exists" % [id, m])
	for m in sums:
		eq(sums[m], 100, m)
		check(DataTables.table("res://data/stats/encounters.csv").has(m), m + " has an encounter row")

func test_ch1_encounter_rates() -> void:
	var e := "res://data/stats/encounters.csv"
	eq(_i(e, "caravan_road", "rate_256"), 8)
	eq(_i(e, "cistern_b1", "rate_256"), 12)
	eq(_i(e, "cistern_b2", "rate_256"), 12)
	eq(_i(e, "tamar", "rate_256"), 0)
	eq(_i(RU, "GRACE_STEPS"), 8)
	eq(_i(RU, "ENCOUNTER_RATE_DEN"), 256)

func test_start_state() -> void:
	var s := "res://data/stats/start.csv"
	eq(DataTables.row(s, "EDRIC_WEAPON").value, "IRONSWD")
	eq(DataTables.row(s, "EDRIC_ARMOR").value, "LEATHER")
	eq(DataTables.row(s, "EDRIC_HELM").value, "HOOD")
	eq(_i(s, "START_GELD"), 50)
	for g in ["IRONSWD", "LEATHER", "HOOD"]:
		check(DataTables.table("res://data/items/gear.csv").has(g), g + " in gear.csv")

## Pass 6: cracked T2 = max charge 10 / 2 = 5 (brief M1 exit: "T2 cracked, max charge 5").
func test_tamar_token_cracked_max_5() -> void:
	var t := DataTables.row("res://data/magic/tokens.csv", "TAMAR")
	var tier := DataTables.row("res://data/magic/token_tiers.csv", "T%s" % t.start_tier)
	eq(int(tier.max_charge) / DataTables.int_of("res://data/magic/magic_rules.csv", "CRACKED_MAX_CHARGE_DIV"), 5)

func test_warden_worked_example() -> void:
	# Pass 12 §5 Warden check (L4064-4068): Edric Lv 3 FIGHT ~24/hit; Warden ~11/hit vs 69 HP.
	var w := DataTables.row(EN, "WARDEN")
	var ed := DataTables.row(GR, "EDRIC_L3")
	var sword := DataTables.int_of("res://data/items/gear.csv", "IRONSWD", "atk")
	var base := (sword + int(ed.str)) * (3 + int(ed.str)) / 16
	eq(base * 100 / (100 + int(w.def)), 24, "FIGHT per hit")
	var edef := DataTables.int_of("res://data/items/gear.csv", "LEATHER", "def") + DataTables.int_of("res://data/items/gear.csv", "HOOD", "def") + int(ed.vit) / 2
	var wb := int(w.atk) * (int(w.lv) + int(w.atk)) / 8
	eq(wb * 100 / (100 + edef), 11, "Warden per hit")
	eq(int(ed.hp), 69)

func test_location_order_locked() -> void:
	var order := []
	var t := DataTables.table("res://data/maps/location_order.csv")
	var ids := t.keys()
	ids.sort_custom(func(a, b): return int(t[a].order) < int(t[b].order))
	for id in ids:
		order.append(t[id].location)
	eq(order, ["naming", "caravan_road", "tamar", "cistern", "tamar_well_dusk", "contract_break", "night_road", "broken_shrine", "chapter_end"])
	eq(DataTables.row("res://data/audio/location_music.csv", "CISTERN").cue, "M20")

func test_token_list_names_locked_table() -> void:
	var L := "res://data/magic/token_list_names.csv"
	var t := DataTables.table(L)
	for id in t:
		eq(TextFit.check_name(String(t[id].list_name)).size(), 0, id + " <= 8 and FONT_CHARSET only")
		check(t[id].kind in ["lesser", "master", "gray"], id)
		check((t[id].kind == "master") == (t[id].marker_icon == "ICON_MASTER_MARKER"), id + " marker only on masters")
		eq(t[id].status, "BIBLE", id)
	var masters := []
	for id in t:
		if t[id].kind == "master":
			masters.append(t[id].list_name)
	eq(masters, ["FIRE", "WATER", "WIND", "EARTH", "ICE", "BOLT"])
	eq(t["GRAY"].list_name, "GRAY")
	eq([t["LESSER_TAMAR"].list_name, t["LESSER_SEACAVES"].list_name, t["LESSER_SOLENNE"].list_name], ["TAMAR", "SEACAVES", "SOLENNE"])
	eq(DataTables.token_list_label("TAMAR"), {"text": "TAMAR", "icon": ""})
	eq(DataTables.token_list_label("MASTER_LIGHTNING"), {"text": "BOLT", "icon": "ICON_MASTER_MARKER"}, "BOLT in lists")
	for id in DataTables.table("res://data/magic/tokens.csv"):
		check(t.has(DataTables.table("res://data/magic/tokens.csv")[id].list_id), id + " list_id resolves")
	eq(DataTables.row("res://data/text/target_names.csv", "CITYBELL").name, "CITYBELL")
	eq(TextFit.check_name("CITYBELL").size(), 0)

func test_name_caps_8() -> void:
	for p in ["res://data/stats/enemies.csv", "res://data/items/items.csv", "res://data/items/gear.csv", "res://data/magic/spells.csv"]:
		for id in DataTables.table(p):
			var r: Dictionary = DataTables.table(p)[id]
			var n: String = r.get("name", id)
			eq(TextFit.check_name(n).size(), 0, "%s name '%s': <= 8, FONT_CHARSET only (Pass 11 §4)" % [p, n])

func test_pass11_s6_touch_rulings() -> void:
	var T := "res://data/ui/touch_rules.csv"
	eq(DataTables.int_of(T, "IOS_BOTTOM_INSET_PT", "value"), 21)
	eq([DataTables.int_of(T, "SAFE_H_IPHONE15_16_PT", "value"), DataTables.int_of(T, "SAFE_H_IPHONE14_PT", "value"), DataTables.int_of(T, "SAFE_H_IPHONE16PRO_PT", "value")], [372, 369, 381])
	eq([DataTables.int_of(T, "FIGHT_TAPS_DEFAULT_TARGET", "value"), DataTables.int_of(T, "FIGHT_TAPS_OTHER_TARGET", "value")], [2, 3])
	# 364 pt column fits every locked safe height (CC-01)
	for k in ["SAFE_H_IPHONE15_16_PT", "SAFE_H_IPHONE14_PT", "SAFE_H_IPHONE16PRO_PT"]:
		check(ThumbBarLayout.column_height_pt(5) <= DataTables.int_of(T, k, "value"), k)
	var P := "res://data/ui/battle_party_positions.csv"
	var ys := []
	for s in ["1", "2", "3", "4"]:
		eq(DataTables.int_of(P, s, "x"), 208)
		eq(DataTables.int_of(P, s, "companion_x"), 236, "C1: 4 px gap (Pass 11 §6)")
		ys.append(DataTables.int_of(P, s, "y"))
	eq(ys, [8, 48, 88, 128])
	var S := "res://data/art/sprite_sizes.csv"
	# battle party sprites are 24x32 (Pass 11 §3); the last one must clear the box at y 160
	check(128 + 32 <= 160, "party slot 4 clears the box")
	eq([DataTables.int_of(S, "EDRIC", "w"), DataTables.int_of(S, "EDRIC", "h"), DataTables.int_of(S, "EDRIC", "facings"), DataTables.int_of(S, "EDRIC", "walk_frames")], [16, 24, 4, 3])
	eq([DataTables.int_of(S, "BELL_WARDEN", "w"), DataTables.int_of(S, "BELL_WARDEN", "h")], [64, 64])

## Locked sprite frame sizes (SL 2026-11-26, Pass 11 §3) and the art check that enforces them.
func test_sprite_frame_sizes_locked_and_checked() -> void:
	var S := "res://data/art/sprite_sizes.csv"
	for r in [["FIELD_CHARACTER", 16, 24], ["BATTLE_PARTY", 24, 32], ["BELL_WARDEN", 64, 64]]:
		eq([DataTables.int_of(S, r[0], "w"), DataTables.int_of(S, r[0], "h")], [r[1], r[2]], r[0])
	check(DataTables.int_of(S, "BATTLE_PARTY", "h") <= 40, "party frame fits the 40 px battle row")
	var A = load("res://tools/check_art.gd")
	eq(A.frame_id_for("res://assets/sprites/field/edric.png"), "FIELD_CHARACTER")
	eq(A.frame_id_for("res://assets/sprites/battle/edric.png"), "BATTLE_PARTY")
	eq(A.frame_id_for("res://assets/sprites/battle/bell_warden.png"), "BELL_WARDEN")
	eq(A.frame_errors("res://assets/sprites/field/edric.png", 144, 24).size(), 0, "9 field frames")
	eq(A.frame_errors("res://assets/sprites/field/edric.png", 144, 32).size(), 1, "wrong height")
	eq(A.frame_errors("res://assets/sprites/battle/edric.png", 72, 32).size(), 0)
	eq(A.frame_errors("res://assets/sprites/battle/bell_warden.png", 64, 64).size(), 0)
	eq(A.frame_errors("res://assets/sprites/battle/bell_warden.png", 96, 64).size(), 1, "Warden is 64x64, not 96x64")
	eq(A.frame_errors("res://assets/debug/test_pattern_256x224.png", 256, 224).size(), 0, "non-sprite PNGs unaffected")
