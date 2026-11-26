extends TestCase
## M1-32 caravan road (bible L1136–L1150 / L4391): map load, 4-of-8 palette cap,
## trigger column, flag-gated east exit, scripted walk to fight 1.

func _walk(m: FieldModel, dir: String) -> Array:
	var ev := m.tick({dir: true})
	var all := ev.duplicate()
	while m.moving:
		all.append_array(m.tick({}))
	return all

func _npc(map: FieldMap, id: String) -> Dictionary:
	for n in map.npcs:
		if String(n.id) == id:
			return n
	return {}

func test_caravan_road_loads_48x14_noon_layout_and_start() -> void:
	var map := FieldMap.load_map("caravan_road")
	eq(map.size, Vector2i(48, 14))
	eq(map.ground.size(), 14)
	eq(map.objects.size(), 14)
	eq(map.start_cell, Vector2i(3, 8))
	eq(String(map.start_facing), "right")
	check(not map.blocked(map.start_cell), "start is walkable")
	# West end and the north/south dune edges are solid; east road is open.
	check(map.blocked(Vector2i(0, 8)), "west end is dune")
	check(map.blocked(Vector2i(3, 0)) and map.blocked(Vector2i(3, 13)), "north/south edges are dune")
	check(not map.blocked(Vector2i(47, 8)), "east exit lane is walkable")
	# Six wagons on row 5, grain wagon at x 38 (2 metatiles wide).
	for x in [6, 12, 18, 24, 30, 38]:
		check(map.blocked(Vector2i(x, 5)) and map.blocked(Vector2i(x + 1, 5)), "wagon at x %d" % x)
		eq(String(map.objects[5][x]), "wagon_w")
		eq(String(map.objects[5][x + 1]), "wagon_e")

func test_caravan_road_uses_four_of_eight_sprite_palettes() -> void:
	var map := FieldMap.load_map("caravan_road")
	var pals := FieldMap.sprite_palettes(map.npcs)
	eq(pals.size(), 4, ",".join(pals))
	eq(FieldMap.palette_cap_error("caravan_road", map.npcs), "")
	for want in ["edric", "tobin", "tally_hand", "pilgrim"]:
		check(want in pals, want)
	for banned in ["tally_guard", "townsman_stall_keeper", "townsman_old_man", "townswoman", "child_girl", "child_child", "precentor", "townsman_camel_trader"]:
		check(not (banned in pals), "no " + banned)
	# Over-cap still fails the shared check.
	var day: Array = map.npcs.duplicate()
	day.append({"sprite": "precentor", "palette": "precentor"})
	day.append({"sprite": "child", "palette": "child_girl"})
	day.append({"sprite": "child", "palette": "child_child"})
	day.append({"sprite": "townswoman", "palette": "townswoman"})
	day.append({"sprite": "townsman", "palette": "townsman_old_man"})
	check(FieldMap.palette_cap_error("caravan_road", day).begins_with("caravan_road: 9 sprite palettes > 8"), "9 fails")

func test_caravan_road_npc_placements_and_sheets() -> void:
	var map := FieldMap.load_map("caravan_road")
	check(FileAccess.file_exists("res://assets/art/sprites/field/pilgrim.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/pilgrim.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tobin.png"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tally.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tally_hand.hex"))
	var axle := _npc(map, "AXLE_HAND")
	eq(axle.cell, Vector2i(7, 7))
	eq(String(axle.sprite), "tally")
	eq(String(axle.palette), "tally_hand")
	eq(String(axle.beat), "")
	var hollin := _npc(map, "HOLLIN_HAND")
	eq(hollin.cell, Vector2i(25, 7))
	eq(String(hollin.sprite), "tally")
	eq(String(hollin.palette), "tally_hand")
	eq(String(hollin.beat), "ch1_hollin_1")
	var tobin := _npc(map, "TOBIN")
	eq(tobin.cell, Vector2i(39, 7))
	eq(String(tobin.facing), "left")
	eq(String(tobin.sprite), "tobin")
	eq(String(tobin.beat), "ch1_tobin_after_1")
	var hum := _npc(map, "PILGRIM_HUMMER")
	eq(hum.cell, Vector2i(5, 9))
	eq(String(hum.sprite), "pilgrim")
	eq(String(hum.palette), "pilgrim")
	eq(_npc(map, "PILGRIM_A").cell, Vector2i(4, 6))
	eq(_npc(map, "PILGRIM_C").cell, Vector2i(8, 9))
	# Pilgrims stand on this map (no walk in data): empty beats, idle facings only.
	for id in ["PILGRIM_A", "PILGRIM_HUMMER", "PILGRIM_C"]:
		eq(String(_npc(map, id).beat), "")

func test_opener_auto_scene_and_fight1_trigger_block_the_exit() -> void:
	var map := FieldMap.load_map("caravan_road")
	eq(String(map.auto_scene.get("beat", "")), "ch1_road_2")
	eq(String(map.auto_scene.get("flag", "")), "ch1_road_opener_done")
	# Full-width column at x 37, y 6–9.
	for y in range(6, 10):
		var t: Dictionary = map.trigger_at(Vector2i(37, y), {})
		check(not t.is_empty(), "trigger at 37,%d" % y)
		eq(String(t.id), "FIGHT_1")
		eq(String(t.formation), "ROAD_TUTORIAL")
		eq(t.beats, ["ch1_road_scene_a_1", "ch1_grain_wagon_1"])
		eq(String(t.set_flag), "ch1_fight1_done")
	# Spent after the fight: no trigger, east exit opens.
	var spent := {"ch1_fight1_done": 1}
	check(map.trigger_at(Vector2i(37, 8), spent).is_empty(), "trigger spent after fight 1")
	var ex: Dictionary = map.exit_at(Vector2i(47, 8), spent)
	eq(String(ex.to), "TAMAR_DEV")
	check(map.exit_at(Vector2i(47, 8), {}).is_empty(), "exit shut until the flag")
	# Can't reach the exit without crossing the trigger: dunes close y 0–4 and 10–13,
	# and a PLACEHOLDER rock at [37,5] closes the wagon-shoulder bypass (1-tile fix).
	check(map.blocked(Vector2i(37, 5)), "rock at 37,5 closes the shoulder bypass")
	for y in range(14):
		if y >= 6 and y <= 9:
			check(not map.blocked(Vector2i(37, y)), "road at trigger y %d" % y)
		elif y != 5:
			check(map.blocked(Vector2i(37, y)), "no way around at y %d" % y)

func test_scripted_walk_hits_fight1_then_flag_opens_the_east_exit() -> void:
	var m := FieldModel.new(FieldMap.load_map("caravan_road"))
	eq(m.cell, Vector2i(3, 8))
	var hit := {}
	while m.cell.x < 37:
		var ev := _walk(m, "right")
		for e in ev:
			if e.type == "trigger":
				hit = e.trigger
	eq(m.cell, Vector2i(37, 8))
	eq(String(hit.id), "FIGHT_1")
	eq(String(hit.formation), "ROAD_TUTORIAL")
	# Before the flag the model cannot emit the Tamar exit (player is also still on the trigger).
	check(m.map.exit_at(Vector2i(47, 8), m.flags).is_empty())
	# After a win the flag spends the trigger and the road east is open.
	m.flags["ch1_fight1_done"] = 1
	check(m.map.trigger_at(m.cell, m.flags).is_empty())
	var exit_ev := {}
	while m.cell.x < 47:
		var ev2 := _walk(m, "right")
		for e2 in ev2:
			if e2.type == "exit":
				exit_ev = e2.exit
	eq(m.cell, Vector2i(47, 8))
	eq(String(exit_ev.to), "TAMAR_DEV")

func test_fight1_is_two_dunerats_run_disabled() -> void:
	var row: Dictionary = DataTables.row("res://data/stats/formations.csv", "ROAD_TUTORIAL")
	eq(String(row.members), "DUNERAT DUNERAT")
	eq(int(row.scripted), 1)
	eq(int(row.run_allowed), 0)
	var b := BattleModel.new("ROAD_TUTORIAL", Pcg32.new())
	check(b != null)
	eq(String(b.formation), "ROAD_TUTORIAL")
