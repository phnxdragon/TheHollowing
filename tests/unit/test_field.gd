extends TestCase
## M1-11 field (first playable): TAMAR_DEV map data, collision, turn-on-bump, talk, trigger.

func _walk(m: FieldModel, dir: String) -> Array:
	var ev := m.tick({dir: true})
	var all := ev.duplicate()
	while m.moving:
		all.append_array(m.tick({}))
	return all

func test_map_loads_with_two_layers_and_start() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	check(map != null)
	eq(map.ground.size(), map.size.y, "ground rows")
	eq(map.objects.size(), map.size.y, "objects rows")
	eq(map.start_cell, Vector2i(7, 12))
	check(not map.blocked(map.start_cell), "start is walkable")
	check(map.blocked(Vector2i(-1, 0)) and map.blocked(Vector2i(map.size.x, 0)), "out of bounds is solid")

func test_npc_blocks_and_talk_needs_facing_and_confirm() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var npc: Dictionary = map.npcs[0]
	check(map.blocked(npc.cell), "NPC cell is solid")
	var m := FieldModel.new(map)
	m.cell = npc.cell + Vector2i(-1, 0)
	m.facing = &"up"
	eq(m.tick({"confirm": true}), [], "not facing: no talk")
	var ev := m.tick({"right": true})
	eq(ev, [{"type": "bump"}], "bump into the NPC")
	eq(m.facing, &"right", "bump turns to face")
	ev = m.tick({"confirm": true})
	eq(ev.size(), 1)
	eq(ev[0].type, "talk")
	eq(String(ev[0].npc.id), String(npc.id))

func test_step_takes_walk_frames_and_trigger_fires_on_arrival() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var t: Dictionary = map.triggers[0]
	var m := FieldModel.new(map)
	m.flags["ch1_dusk"] = 1  # Warden trigger is dusk-only (Pass 7 §7)
	m.cell = t.cell + Vector2i(0, 1)
	var ev := m.tick({"up": true})
	check(m.moving and m.cell == t.cell, "move started")
	var frames := 1
	while m.moving:
		ev = m.tick({})
		frames += 1
	eq(frames - 1, DataTables.int_of(FieldModel.RULES, "WALK_FRAMES_PER_METATILE"), "frames per metatile")
	eq(ev.size(), 2)
	eq(ev[1].type, "trigger")
	eq(String(ev[1].trigger.formation), "WARDEN_FIGHT")

func test_solid_object_blocks() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var found := false
	for y in map.size.y:
		for x in map.size.x:
			var c := Vector2i(x, y)
			if map.blocked(c) or map.npc_at(c).size() > 0:
				continue
			for d in FieldModel.DIRS:
				var to: Vector2i = c + FieldModel.DIRS[d]
				if map.in_bounds(to) and map.blocked(to) and map.npc_at(to).is_empty():
					var m := FieldModel.new(map)
					m.cell = c
					eq(m.tick({String(d): true}), [{"type": "bump"}], "bump at %s" % c)
					eq(m.cell, c, "did not move")
					found = true
					break
			if found: break
		if found: break
	check(found, "map has a solid tile next to a walkable one")

func test_stall_empty_not_referenced() -> void:
	var txt := FileAccess.get_file_as_string("res://data/maps/tamar_dev.json")
	check(not txt.contains("stall_empty"), "stall_empty is cut (SL R2)")

## SL L4364 (d): fail any map over 8 unique sprite palettes, Edric included.
func test_sprite_palette_cap_per_map() -> void:
	var m := FieldMap.load_map("TAMAR_DEV")
	eq(FieldMap.palette_cap_error("TAMAR_DEV", m.npcs), "")
	eq(FieldMap.sprite_palettes(m.npcs)[0], "edric", "Edric counts")
	# Tamar by day (L4372): Edric, stall keeper, old man, townswoman, child, girl, Tally guard, Precentor = 8
	var day := []
	for p in ["townsman_stall_keeper", "townsman_old_man", "townswoman", "child_child", "child_girl", "tally_guard", "precentor"]:
		day.append({"sprite": p.get_slice("_", 0), "palette": p})
	day.append({"sprite": "townsman", "palette": "townsman_old_man"})   # a second old man shares a palette
	eq(FieldMap.sprite_palettes(day).size(), 8)
	eq(FieldMap.palette_cap_error("TAMAR_DAY", day), "")
	day.append({"sprite": "pilgrim", "palette": "pilgrim"})
	check(FieldMap.palette_cap_error("TAMAR_DAY", day).begins_with("TAMAR_DAY: 9 sprite palettes > 8"), "9 fails")
	# The first-playable day street is TAMAR_DEV: the ruled 8, no pilgrim, no Tally hand.
	var pals := FieldMap.sprite_palettes(m.npcs)
	eq(pals.size(), 8, ",".join(pals))
	eq(FieldMap.palette_cap_error("TAMAR_DEV", m.npcs), "")
	for want in ["edric", "townsman_stall_keeper", "townsman_old_man", "townswoman", "child_girl", "child_child", "tally_guard", "precentor"]:
		check(want in pals, want)
	for banned in ["pilgrim", "tally_hand", "graybox", "townsman_camel_trader"]:
		check(not (banned in pals), "no " + banned)
	var txt := FileAccess.get_file_as_string("res://data/maps/tamar_dev.json")
	check(not txt.contains("pilgrim") and not txt.contains("tally_hand"))
	check(not txt.contains("CAMEL_TRADER") and not txt.contains("townsman_camel_trader"), "camel trader is off the day street")
	check(txt.contains("PRECENTOR"))
	var girl: Dictionary = m.npcs[0]
	eq(String(girl.id), "WELL_GIRL")
	eq(String(girl.sprite), "child")
	eq(String(girl.palette), "child_girl")
	var kid: Dictionary = {}
	for n in m.npcs:
		if String(n.id) == "CHILD":
			kid = n
			break
	eq(String(kid.sprite), "child")
	eq(String(kid.palette), "child_child")

func test_npc_walk_is_16_ticks_edric_stays_8() -> void:
	eq(DataTables.int_of(FieldModel.RULES, "NPC_WALK_TICKS_PER_FRAME"), 16)
	eq(DataTables.row(FieldModel.RULES, "NPC_WALK_TICKS_PER_FRAME").status, "PLACEHOLDER")
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/sprites/field/edric.anim.json"))
	for k in anim.states:
		if String(k).begins_with("walk_"):
			for tick in anim.states[k].ticks:
				eq(int(tick), 8, String(k))

func test_townswoman_child_precentor_and_tally_sheets_are_imported() -> void:
	check(FileAccess.file_exists("res://assets/art/sprites/field/townsman.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/townsman_old_man.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/townswoman.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/townswoman.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/child.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/child_girl.hex"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/child_child.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/precentor.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/precentor.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tally.png"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tally.hex"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tally_hand.hex"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tally_guard.hex"))
	check(not FileAccess.file_exists("res://assets/art/sprites/field/tally_guard.png"), "tally is one sheet; guard is a palette")
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/townsman_camel_trader.hex"), "camel trader swap stays authored")
	var m := FieldMap.load_map("TAMAR_DEV")
	var pr: Dictionary = {}
	var tg: Dictionary = {}
	for n in m.npcs:
		if String(n.id) == "PRECENTOR":
			pr = n
		elif String(n.id) == "TALLY_GUARD":
			tg = n
	eq(String(pr.sprite), "precentor")
	eq(String(pr.palette), "precentor")
	eq(pr.cell, Vector2i(11, 9))
	check(not str(pr.get("status", "")).begins_with("PLACEHOLDER"))
	eq(String(tg.sprite), "tally")
	eq(String(tg.palette), "tally_guard")
	eq(tg.cell, Vector2i(10, 10))
	check(not str(tg.get("status", "")).begins_with("PLACEHOLDER"))

func test_npc_without_a_beat_does_not_talk() -> void:
	# A beat-less NPC with no keys and no shop stays silent. The stall keeper has no beat
	# but opens TAMAR_STALL (M1-13) until its ch1_dusk lost_at flag is set.
	var map := FieldMap.load_map("TAMAR_DEV")
	var stall: Dictionary = {}
	for n in map.npcs:
		if String(n.id) == "STALL_KEEPER":
			stall = n
			break
	check(not stall.is_empty())
	eq(String(stall.get("beat", "")), "")
	eq((stall.get("keys", []) as Array).size(), 0)
	eq(String(stall.get("shop", "")), "TAMAR_STALL")
	var silent := stall.duplicate()
	silent["shop"] = ""
	check(not FieldModel.npc_talkable(silent), "no beat, keys or shop: silent")
	var m := FieldModel.new(map)
	m.cell = stall.cell + Vector2i(-1, 0)
	m.facing = &"right"
	var ev := m.tick({"confirm": true})
	eq(ev.size(), 1)
	eq(String(ev[0].type), "talk", "stall keeper opens the shop by day")
	var dusk := FieldModel.new(map)
	dusk.flags = {"ch1_dusk": 1}
	dusk.cell = stall.cell + Vector2i(-1, 0)
	dusk.facing = &"right"
	eq(dusk.tick({"confirm": true}), [], "after dusk the stall has no text (locked)")
	check(not map.npc_present(stall, {"ch1_dusk": 1}), "after dusk the tile is empty")
	check(map.npc_present(stall, {}), "keeper there by day")

func test_old_man_townswoman_and_child_talk_on_tamar_day() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var want := {
		"OLD_MAN": "ch1_tamar_3",
		"TOWNSWOMAN": "ch1_tamar_4",
		"CHILD": "ch1_tamar_6",
	}
	var keys := {
		"ch1_tamar_3": "CH1_TAMAR_03",
		"ch1_tamar_4": "CH1_TAMAR_04",
		"ch1_tamar_6": "CH1_TAMAR_06",
	}
	for n in map.npcs:
		if not want.has(String(n.id)):
			continue
		eq(String(n.beat), String(want[String(n.id)]), String(n.id))
		check(FieldModel.npc_talkable(n), String(n.id))
		var m := FieldModel.new(map)
		# stand west of the NPC and face them, or east if needed
		m.cell = n.cell + Vector2i(-1, 0)
		m.facing = &"right"
		if map.npc_at(m.facing_cell()).is_empty():
			m.cell = n.cell + Vector2i(1, 0)
			m.facing = &"left"
		var ev := m.tick({"confirm": true})
		eq(ev.size(), 1, String(n.id))
		eq(String(ev[0].type), "talk")
		eq(String(ev[0].npc.id), String(n.id))
		var found := false
		for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
			if String(r["beat"]) == String(n.beat) and String(r["key"]) == String(keys[String(n.beat)]):
				found = true
		check(found, String(n.id) + " binds " + String(keys[String(n.beat)]))
	# Tamar by day has no pilgrim lines (SG-06).
	for n in map.npcs:
		check(String(n.sprite) != "pilgrim", String(n.id))
		check(String(n.beat) != "ch1_tamar_7", String(n.id))

func test_tobin_sheet_is_imported_and_is_not_on_tamar_day() -> void:
	check(FileAccess.file_exists("res://assets/art/sprites/field/tobin.png"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/tobin.anim.json"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/tobin.hex"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/precentor.png"))
	var m := FieldMap.load_map("TAMAR_DEV")
	var pals := FieldMap.sprite_palettes(m.npcs)
	eq(pals.size(), 8, ",".join(pals))
	eq(FieldMap.palette_cap_error("TAMAR_DEV", m.npcs), "")
	check(not ("tobin" in pals), "Tobin is off the Tamar day street")
	var txt := FileAccess.get_file_as_string("res://data/maps/tamar_dev.json")
	check(not txt.contains("tobin") and not txt.contains("TOBIN"))


func test_warden_trigger_is_dusk_gated_and_confirm_faces_well() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var m := FieldModel.new(map)
	m.cell = Vector2i(9, 10)
	m.facing = &"up"
	check(map.is_well(m.facing_cell()), "facing the well from [9,10]")
	check(map.trigger_at(Vector2i(9, 10), {}).is_empty(), "Warden trigger is inert by day")
	var dusk: Dictionary = map.trigger_at(Vector2i(9, 10), {"ch1_dusk": 1})
	eq(String(dusk.get("formation", "")), "WARDEN_FIGHT")
	var ev: Array = m.tick({"confirm": true})
	eq(ev[0].type, "well")
