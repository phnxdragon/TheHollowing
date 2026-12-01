extends TestCase
## M1-15 Scene A dusk walk-up (Pass 7 §7 Ch 1, bible 9c8512f8).
## DEV_WARDEN is removed. ch1_dusk is set by the cistern-job fade (PLACEHOLDER
## until M1-14). WAKE spawn is [8,11] facing up. Orrin is stand-only at [12,9].

const ROOT := "user://test_tmp/m1_15_scene_a"

func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameSave")

func _install() -> void:
	_rm(ROOT)
	var gs := _gs()
	gs.backend = LocalSaveBackend.new(ROOT + "/saves", ROOT + "/local")
	gs.settings = SettingsStore.new(ROOT + "/local/settings.json").load_or_default()
	gs.state_provider = Callable()
	gs.live = {}

func _restore() -> void:
	var gs := _gs()
	gs.backend = LocalSaveBackend.new()
	gs.settings = SettingsStore.shared()
	gs.state_provider = Callable()
	gs.live = {}
	_rm(ROOT)

func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)

func _session(map_id: String = "TAMAR_DEV") -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, map_id)
	return [world, s]

func _free(pair: Array) -> void:
	for n in [pair[1], pair[0]]:
		if n != null and is_instance_valid(n):
			n.free()

func _key(s: PlaySession) -> String:
	if s.text == null or s.text.model == null:
		return ""
	return String(s.text.model.current().get("key", ""))

func _advance_box(s: PlaySession) -> void:
	if s.text == null or s.text.model == null or s.state != &"text":
		return
	if s.text.model.index < s.text.model.rows.size() - 1:
		s.text.model.shown = s.text.model.full_text().length()
		s.text.model.phase = TextBoxModel.Phase.WAIT
		s.text.model._next()
		if s.text.model.phase == TextBoxModel.Phase.DONE:
			s._on_text_done(s.text.model.choices if s.text.model.choices else {})
		return
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done(s.text.model.choices if s.text.model.choices else {})

func _advance_all_text(s: PlaySession, cap: int = 16) -> PackedStringArray:
	var keys := PackedStringArray()
	var n := 0
	while s.state == &"text" and n < cap:
		var k := _key(s)
		if k != "" and (keys.is_empty() or keys[keys.size() - 1] != k):
			keys.append(k)
		_advance_box(s)
		n += 1
	return keys

func _npc(map: FieldMap, id: String) -> Dictionary:
	for n in map.npcs:
		if String(n.id) == id:
			return n
	return {}

func _ids_present(map: FieldMap, flags: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for n in map.present_npcs(flags):
		out.append(String(n.id))
	return out

func _walk_onto(m: FieldModel, to: Vector2i) -> Array:
	var ev: Array = []
	var guard := 0
	while m.cell != to and guard < 64:
		var d := &"up"
		if m.cell.x < to.x:
			d = &"right"
		elif m.cell.x > to.x:
			d = &"left"
		elif m.cell.y < to.y:
			d = &"down"
		else:
			d = &"up"
		ev = m.tick({String(d): true})
		while m.moving:
			ev.append_array(m.tick({}))
		guard += 1
	return ev


func test_orrin_field_sprite_is_hash_locked_stand_only() -> void:
	# bible 9c8512f8 / SL QA 00:15: stand down/up/left, right mirrored, no walk cycle.
	check(FileAccess.file_exists("res://assets/art/sprites/field/orrin.png"))
	check(FileAccess.file_exists("res://assets/art/sprites/field/orrin.anim.json"))
	check(FileAccess.file_exists("res://assets/art/palettes/sprites/orrin_field.hex"))
	var anim: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/sprites/field/orrin.anim.json"))
	eq(int(anim.frame_size[0]), 16)
	eq(int(anim.frame_size[1]), 24)
	check(anim.states.has("idle_down") and anim.states.has("idle_up") and anim.states.has("idle_left"))
	check(bool(anim.states.idle_right.get("flip_h", false)), "right is a runtime flip of left")
	check(not anim.states.has("walk_left"), "M1 has no walk cycle")


func test_schema_palette_flag_sets_stay_at_or_under_8() -> void:
	# check_data.gd walks these states so Orrin does not inflate the day cap.
	var map := FieldMap.load_map("TAMAR_DEV")
	var sets: Array = map.palette_flag_sets()
	eq(sets.size(), 3)
	eq(map.sprite_palettes_for(sets[0]).size(), 8, "day")
	eq(map.sprite_palettes_for(sets[1]).size(), 3, "dusk")
	eq(map.sprite_palettes_for(sets[2]).size(), 4, "dusk after the Warden")
	for flags in sets:
		eq(map.palette_cap_error_for(flags), "")


func test_no_dev_warden_string_in_shipped_data() -> void:
	# QC gate: DEV_WARDEN must be gone from the shipped build, not just unused.
	for path in [
		"res://data/maps/tamar_dev.json",
		"res://src/game/play_session.gd",
		"res://src/field/field_map.gd",
	]:
		var txt := FileAccess.get_file_as_string(path)
		check(not txt.contains("DEV_WARDEN"), path)


func test_dusk_roster_palettes_and_exit_and_trigger() -> void:
	# bible 9c8512f8: day NPCs as built; dusk only PRECENTOR + GIRL; Orrin after the Warden.
	# Dusk palettes with Orrin: 4 of 8 (Edric, Precentor, child, orrin_field).
	var map := FieldMap.load_map("TAMAR_DEV")
	var day_ids := _ids_present(map, {})
	check("WELL_GIRL" in day_ids and "PRECENTOR" in day_ids and "STALL_KEEPER" in day_ids)
	check(not ("ORRIN" in day_ids), "Orrin is absent by day")
	eq(map.sprite_palettes_for({}).size(), 8)
	eq(map.palette_cap_error_for({}), "")

	var dusk := {"ch1_dusk": 1}
	var dusk_ids := _ids_present(map, dusk)
	eq(dusk_ids, PackedStringArray(["WELL_GIRL", "PRECENTOR"]), "dusk: only the girl and the Precentor")
	eq(String(map.npc_facing(_npc(map, "WELL_GIRL"), dusk)), "right")
	eq(String(map.npc_facing(_npc(map, "PRECENTOR"), dusk)), "left")
	eq(map.sprite_palettes_for(dusk).size(), 3, ",".join(map.sprite_palettes_for(dusk)))
	eq(map.palette_cap_error_for(dusk), "")

	var after := {"ch1_dusk": 1, "ch1_warden_down": 1}
	var after_ids := _ids_present(map, after)
	check("ORRIN" in after_ids and "PRECENTOR" in after_ids and "WELL_GIRL" in after_ids)
	eq(after_ids.size(), 3)
	var orrin: Dictionary = _npc(map, "ORRIN")
	eq(orrin.cell, Vector2i(12, 9))
	eq(String(map.npc_facing(orrin, after)), "left")
	eq(String(orrin.get("palette", "")), "orrin_field")
	var pals := map.sprite_palettes_for(after)
	eq(pals.size(), 4, ",".join(pals))
	eq(map.palette_cap_error_for(after), "")
	for want in ["edric", "precentor", "child_girl", "orrin_field"]:
		check(want in pals, want)

	# Adjacent cells, no tile move (SL 00:15 spacing ruling).
	eq((_npc(map, "ORRIN").cell - _npc(map, "PRECENTOR").cell).x, 1)

	check(not map.blocked(Vector2i(7, 13), {}), "south exit is open by day")
	check(map.blocked(Vector2i(7, 13), dusk), "south exit [7,13] is solid at dusk")

	var t_day: Dictionary = map.trigger_at(Vector2i(9, 10), {})
	check(t_day.is_empty(), "Warden trigger is inert by day")
	var t_dusk: Dictionary = map.trigger_at(Vector2i(9, 10), dusk)
	eq(String(t_dusk.get("id", "")), "WARDEN")
	eq(String(t_dusk.get("formation", "")), "WARDEN_FIGHT")
	check(not FileAccess.get_file_as_string("res://data/maps/tamar_dev.json").contains("DEV_WARDEN"))

	# Stall objects gone at dusk.
	var stall := false
	for row in map.objects_for(dusk):
		for name in row:
			if String(name).begins_with("stall_"):
				stall = true
	check(not stall, "stall tiles are empty at dusk")


func test_dusk_talk_is_silent_and_step_starts_warden() -> void:
	var map := FieldMap.load_map("TAMAR_DEV")
	var m := FieldModel.new(map)
	m.flags["ch1_dusk"] = 1
	m.cell = Vector2i(10, 9)
	m.facing = &"right"
	eq(String(map.npc_at(m.facing_cell(), m.flags).get("id", "")), "PRECENTOR")
	check(not FieldModel.npc_talkable(map.npc_at(m.facing_cell(), m.flags), m.flags), "Precentor is silent at dusk")
	eq(m.tick({"confirm": true}), [], "no box, no sfx")
	m.cell = Vector2i(7, 9)
	m.facing = &"right"
	eq(String(map.npc_at(m.facing_cell(), m.flags).get("id", "")), "WELL_GIRL")
	check(not FieldModel.npc_talkable(map.npc_at(m.facing_cell(), m.flags), m.flags), "Girl is silent at dusk")
	eq(m.tick({"confirm": true}), [], "no box, no sfx")

	# Stepping onto [9,10], facing it or not, starts the Warden trigger.
	m.cell = Vector2i(8, 10)
	m.facing = &"left"
	var ev := _walk_onto(m, Vector2i(9, 10))
	var kinds: Array = []
	for e in ev:
		kinds.append(e.type)
	check("trigger" in kinds, "arrival on [9,10] fires the Warden, facing or not")
	eq(m.cell, Vector2i(9, 10))


func _fade_alpha(s: PlaySession) -> float:
	if s._screen_fade == null or not is_instance_valid(s._screen_fade):
		return -1.0
	return float(s._screen_fade.alpha)

func _tick_story(s: PlaySession, n: int) -> void:
	for i in n:
		s._tick_story_fade()

func test_cistern_job_fade_sets_dusk_and_plays_scene_a() -> void:
	# PLACEHOLDER until M1-14 (bible 9c8512f8 / SL 00:12).
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	check(int(s.event_flags.get("ch1_dusk", 0)) == 0)
	s.field_model.cell = Vector2i(11, 10)
	s.field_model.facing = &"up"
	var ev: Array = s.field_model.tick({"confirm": true})
	eq(ev[0].type, "talk")
	s._talk(ev[0].npc)
	var keys := PackedStringArray()
	var n := 0
	# Stop when the PLACEHOLDER dusk fade fires so Scene A keys are collected separately.
	while s.state == &"text" and int(s.event_flags.get("ch1_dusk", 0)) == 0 and n < 8:
		var k := _key(s)
		if k != "" and (keys.is_empty() or keys[keys.size() - 1] != k):
			keys.append(k)
		_advance_box(s)
		n += 1
	eq(keys, PackedStringArray([
		"CH1_CISTERN_JOB_01", "CH1_CISTERN_JOB_02", "CH1_CISTERN_JOB_03",
		"CH1_CISTERN_JOB_04", "CH1_CISTERN_JOB_05", "CH1_CISTERN_JOB_06",
	]))
	# QC-055 (bible e18f9603 L4499): 30f out, dusk load + ch1_dusk at black, 30f in.
	eq(s.state, &"fade")
	eq(int(s.event_flags.get("ch1_dusk", 0)), 0, "flag is not set before the dusk load")
	_tick_story(s, 29)
	eq(int(s.event_flags.get("ch1_dusk", 0)), 0)
	check(s.field_model.cell != Vector2i(7, 12) or s._story_fade_phase == &"out", "dusk is not loaded before frame 30")
	eq(s._story_fade_phase, &"out")
	_tick_story(s, 1)
	eq(_fade_alpha(s), 1.0, "screen is black at frame 30")
	eq(int(s.event_flags.get("ch1_dusk", 0)), 1, "cistern-job fade sets ch1_dusk at the load")
	eq(s.field_model.cell, Vector2i(7, 12), "dusk spawn [7,12]")
	eq(String(s.field_model.facing), "up")
	eq(s._story_fade_phase, &"in")
	_tick_story(s, 29)
	eq(s._story_fade_phase, &"in")
	_tick_story(s, 1)
	eq(s._story_fade_phase, &"")
	eq(s.state, &"text", "auto scene plays after the fade-in")
	var dusk_keys := _advance_all_text(s, 8)
	eq(dusk_keys, PackedStringArray([
		"CH1_SCENE_A_DUSK_01", "CH1_SCENE_A_DUSK_02", "CH1_SCENE_A_DUSK_03", "CH1_SCENE_A_DUSK_04",
	]), "verbatim Scene A dusk lines")
	eq(s.state, &"field")
	eq(int(s.event_flags.get("ch1_dusk_scene_a_seen", 0)), 1)
	check(s.field_model.map.blocked(Vector2i(7, 13), s.event_flags), "south exit is solid at dusk")
	_free(pair)
	_restore()


func test_wake_retry_skips_auto_scene_and_spawns_at_8_11() -> void:
	# M1-29 / QC-052 intact: retries show PRECENTOR then the fight.
	# Auto scene does not replay. bible 9c8512f8.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s.party_hp = 20
	s._enter_tamar_dusk()
	# Same 30f/30f fade as the cistern-job path (QC-055). Flag already seen: no auto scene.
	_tick_story(s, 60)
	eq(s.state, &"field")
	eq(s.field_model.cell, Vector2i(7, 12))
	# Walk-up: first visit still has GIRL/SYSTEM/PRECENTOR when HP is below the floor.
	s.field_model.cell = Vector2i(8, 10)
	s.field_model.move_from = Vector2i(8, 10)
	s.field_model.cell = Vector2i(9, 10)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))
	var first := _advance_all_text(s, 8)
	check("CH1_WARDEN_PRE_03" in first)
	eq(s.state, &"battle")
	var ck: Dictionary = _gs().load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	eq(int(ck.data.position[0]), 8)
	eq(int(ck.data.position[1]), 11)
	eq(String(ck.data.facing), "up")
	s.last_result = BattleModel.Result.LOSE
	s.result_choice = "SYS_WIPE_WAKE_AT_CHECKPOINT"
	s._return_from_battle()
	eq(s.state, &"field")
	eq(s.field_model.cell, Vector2i(8, 11))
	eq(String(s.field_model.facing), "up")
	eq(s.state, &"field", "auto scene does not replay after WAKE")
	s.field_model.cell = Vector2i(9, 10)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))
	var retry := _advance_all_text(s, 8)
	eq(retry, PackedStringArray(["CH1_WARDEN_PRE_03"]), "retry: PRECENTOR only, then the fight")
	eq(s.state, &"battle")
	_free(pair)
	_restore()


func test_warden_win_plays_after_boxes_and_orrin_appears() -> void:
	# bible 9c8512f8: after boxes, Orrin at [12,9] facing left, stand-only.
	# SL 00:12 / bible 8dd1a6aa: then fade to night_road [3,8] facing west.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s._load_field("TAMAR_DEV", Vector2i(8, 11), "up")
	s._enter_field()
	s._battle("WARDEN_FIGHT")
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	eq(_key(s), "CH1_WARDEN_AFTER_01")
	check(int(s.event_flags.get("ch1_warden_down", 0)) == 0, "Orrin appears for his line, after the hymn box")
	_advance_box(s)
	eq(_key(s), "CH1_SCENE_A_AFTER_01")
	eq(int(s.event_flags.get("ch1_warden_down", 0)), 1)
	var orrin: Dictionary = s.field_model.map.npc_at(Vector2i(12, 9), s.event_flags)
	eq(String(orrin.get("id", "")), "ORRIN")
	eq(String(s.field_model.map.npc_facing(orrin, s.event_flags)), "left")
	_advance_box(s)
	eq(_key(s), "CH1_SCENE_A_AFTER_02")
	_advance_box(s)
	eq(s.state, &"fade")
	for i in range(PlaySession.NIGHT_ROAD_FADE_FRAMES * 2 + 4):
		s._physics_process(0.0)
	eq(s.field_model.map.id, "night_road")
	eq(s.field_model.cell, Vector2i(3, 8))
	eq(String(s.field_model.facing), "left")
	eq(_key(s), "CH1_CONTRACT_01")
	_free(pair)
	_restore()


func test_dusk_tile_palette_is_tamar_town_dusk_day_is_tamar_town() -> void:
	# bible eaca6645 / L4490–L4491: rose swap at dusk load; day keeps tamar_town.
	# Same tiles and indices; no CanvasModulate or shader; sprite palettes unchanged.
	var map := FieldMap.load_map("TAMAR_DEV")
	eq(map.tile_palette, "tamar_town")
	eq(map.dusk_tile_palette, "tamar_town_dusk")
	eq(map.tile_palette_for({}), "tamar_town")
	eq(map.tile_palette_for({"ch1_dusk": 1}), "tamar_town_dusk")
	eq(map.ground_sheet, "res://assets/art/tiles/tamar/tamar_town.metatiles.json")
	eq(map.objects_sheet, "res://assets/art/tiles/tamar/tamar_town_objects.metatiles.json")

	var tree := Engine.get_main_loop() as SceneTree
	var day_m := FieldModel.new(map)
	var day_v := FieldView.new()
	tree.root.add_child(day_v)
	day_v.setup(day_m)
	eq(day_v.tile_palette_id, "tamar_town")
	_assert_no_tint_or_shader(day_v)

	var dusk_map := FieldMap.load_map("TAMAR_DEV")
	var dusk_m := FieldModel.new(dusk_map)
	dusk_m.flags = {"ch1_dusk": 1}
	var dusk_v := FieldView.new()
	tree.root.add_child(dusk_v)
	dusk_v.setup(dusk_m)
	eq(dusk_v.tile_palette_id, "tamar_town_dusk")
	_assert_no_tint_or_shader(dusk_v)
	# Ground uses the same metatile indices (same sheet, same atlas coords).
	_assert_same_atlas(day_v.ground, dusk_v.ground)
	# Sprite palettes are unchanged by the tile swap (dusk + Orrin is still 4 of 8).
	eq(dusk_map.palette_cap_error_for({"ch1_dusk": 1, "ch1_warden_down": 1}), "")
	eq(dusk_map.sprite_palettes_for({"ch1_dusk": 1, "ch1_warden_down": 1}).size(), 4)
	day_v.free()
	dusk_v.free()


func _assert_no_tint_or_shader(n: Node) -> void:
	check(not (n is CanvasModulate), n.name)
	if n is CanvasItem:
		check((n as CanvasItem).material == null, n.name)
		check((n as CanvasItem).modulate == Color(1, 1, 1, 1), "modulate " + n.name)
	for c in n.get_children():
		_assert_no_tint_or_shader(c)


func _assert_same_atlas(a: TileMapLayer, b: TileMapLayer) -> void:
	var cells_a: Array = a.get_used_cells()
	var cells_b: Array = b.get_used_cells()
	eq(cells_a.size(), cells_b.size())
	for c in cells_a:
		eq(a.get_cell_atlas_coords(c), b.get_cell_atlas_coords(c), str(c))


func test_kesh_budget_is_at_most_48_and_rose_is_the_new_wall_color() -> void:
	# SL 01:40 / 02:06: 16 entries in tamar_town order; wall slot is dusty rose
	# (160,112,120); Kesh total 43/48 including night_road rev b.
	var day := _hex_rows("res://assets/art/palettes/kesh/tamar_town.hex")
	var dusk := _hex_rows("res://assets/art/palettes/kesh/tamar_town_dusk.hex")
	eq(dusk.size(), 16)
	eq(day.size(), dusk.size())
	eq(dusk[0], "000000")
	eq(dusk[8], "a07078", "wall/sand-light slot is dusty rose 160,112,120")
	check(not ("a07078" in day), "rose is new versus tamar_town")
	var kesh := {}
	for pal in ["tamar_town", "cistern", "tamar_well_dusk", "tamar_town_dusk", "night_road"]:
		for h in _hex_rows("res://assets/art/palettes/kesh/%s.hex" % pal):
			if h != "000000":
				kesh[h] = true
	eq(kesh.size(), 43, "Kesh unique %d, want 43/48" % kesh.size())


func _hex_rows(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var s := line.strip_edges().to_lower()
		if s.length() == 6 and s.is_valid_hex_number():
			out.append(s)
	return out


func test_warden_is_inert_after_win_and_checkpoint_is_cleared() -> void:
	# bible e81d8192: once per save lineage. Flag is set on live, then CC-03
	# clears the checkpoint. [9,10] awards no fight, XP, geld, or write.
	# Stay-on-Tamar interim: control returns at dusk, south exit stays solid.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s._load_field("TAMAR_DEV", Vector2i(8, 11), "up")
	s._enter_field()
	# QC pass 26 note 2: create the pre-boss checkpoint so the clear is actually tested.
	s._battle("WARDEN_FIGHT")
	check(_gs().has_checkpoint(), "pre-boss checkpoint exists before the win")
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	eq(int(s.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1, "flag is set on live at once")
	check(not _gs().has_checkpoint(), "CC-03: no post-fight checkpoint")
	_advance_all_text(s, 8)
	for i in range(PlaySession.NIGHT_ROAD_FADE_FRAMES * 2 + 4):
		s._physics_process(0.0)
	eq(s.field_model.map.id, "night_road")
	eq(s.field_model.cell, Vector2i(3, 8))
	var xp := s.party_xp
	var geld := s.geld
	var tamar := FieldMap.load_map("TAMAR_DEV")
	check(tamar.trigger_at(Vector2i(9, 10), s.event_flags).is_empty(), "[9,10] is inert after the win")
	s._load_field("TAMAR_DEV", Vector2i(8, 10), "right")
	s._enter_field(false, false)
	check(s.field_model.map.blocked(Vector2i(7, 13), s.event_flags), "south exit stays solid")
	check(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags).is_empty(), "[9,10] is inert after the win")
	s.field_model.cell = Vector2i(8, 10)
	s.field_model.moving = false
	var ev1 := _walk_onto(s.field_model, Vector2i(9, 10))
	for e in ev1:
		check(e.type != "trigger", "no fight on first step onto [9,10]")
	eq(s.state, &"field")
	check(s.battle_model == null)
	var ev2 := _walk_onto(s.field_model, Vector2i(8, 10))
	for e in ev2:
		check(e.type != "trigger")
	var ev3 := _walk_onto(s.field_model, Vector2i(9, 10))
	for e in ev3:
		check(e.type != "trigger", "no fight on step-off and back")
	eq(s.state, &"field")
	check(s.battle_model == null)
	eq(s.party_xp, xp, "XP unchanged")
	eq(s.geld, geld, "geld unchanged")
	check(not _gs().has_checkpoint(), "stepping [9,10] does not write a checkpoint")
	_free(pair)
	_restore()


func test_warden_loss_does_not_set_won_and_still_retries() -> void:
	# A loss does not set ch1_warden_won; WAKE and the PRECENTOR-only retry stay (QC-052).
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s.party_hp = 20
	s._load_field("TAMAR_DEV", Vector2i(8, 11), "up")
	s._enter_field()
	s.field_model.cell = Vector2i(9, 10)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))
	_advance_all_text(s, 8)
	eq(s.state, &"battle")
	eq(int(s.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 0)
	s.last_result = BattleModel.Result.LOSE
	s.result_choice = "SYS_WIPE_WAKE_AT_CHECKPOINT"
	s._return_from_battle()
	eq(int(s.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 0, "loss does not set the flag")
	eq(s.field_model.cell, Vector2i(8, 11))
	check(not s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags).is_empty(), "trigger still live after a loss")
	s.field_model.cell = Vector2i(9, 10)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))
	var retry := _advance_all_text(s, 8)
	eq(retry, PackedStringArray(["CH1_WARDEN_PRE_03"]), "retry: PRECENTOR only")
	eq(s.state, &"battle")
	_free(pair)
	_restore()


func test_dusk_hex_is_present_and_hash_locked() -> void:
	# QC-053: a missing or hash-mismatched lock must not silently fall back.
	var dusk := "res://assets/art/palettes/kesh/tamar_town_dusk.hex"
	var day := "res://assets/art/palettes/kesh/tamar_town.hex"
	eq(FieldView.palette_hex_error(dusk), "")
	eq(FieldView.palette_hex_error(day), "")
	eq(FileAccess.get_sha256(dusk), FieldView.LOCKED_HEX[dusk])
	check(FieldView.palette_hex_error("res://assets/art/palettes/kesh/does_not_exist.hex") != "", "missing file is an error")
	check(FieldView.palette_hex_error(day) == "" and FileAccess.get_sha256(day) != FieldView.LOCKED_HEX[dusk], "day hex must not satisfy the dusk lock")


func test_warden_won_survives_suspend_and_keeps_tile_inert() -> void:
	# bible e81d8192: the flag reaches disk through a normal save (suspend at
	# field idle). After a suspend and resume, [9,10] stays inert.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s._load_field("TAMAR_DEV", Vector2i(8, 11), "up")
	s._enter_field()
	# QC pass 26 note 2: create the pre-boss checkpoint so the clear is actually tested.
	s._battle("WARDEN_FIGHT")
	check(_gs().has_checkpoint(), "pre-boss checkpoint exists before the win")
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	_advance_all_text(s, 8)
	for i in range(PlaySession.NIGHT_ROAD_FADE_FRAMES * 2 + 4):
		s._physics_process(0.0)
	eq(int(s.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1)
	check(not _gs().has_checkpoint())
	var gs := _gs()
	gs.state_provider = func(): return s.capture_state()
	eq(gs.write_suspend(), OK)
	var sus: Dictionary = gs.read("suspend")
	check(sus.get("ok", false), sus.get("error", ""))
	eq(int(sus.data.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1, "suspend carries ch1_warden_won")
	# Resume into a fresh session, as a field-idle suspend load would.
	_free(pair)
	var pair2 := _session("TAMAR_DEV")
	var s2: PlaySession = pair2[1]
	s2.apply_state(sus.data)
	eq(int(s2.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1)
	s2._load_field("TAMAR_DEV", Vector2i(8, 10), "right")
	s2._enter_field(false, false)
	s2.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s2.field_model.flags = s2.event_flags
	check(s2.field_model.map.trigger_at(Vector2i(9, 10), s2.event_flags).is_empty(), "[9,10] inert after suspend resume")
	s2.field_model.cell = Vector2i(8, 10)
	s2.field_model.moving = false
	for e in _walk_onto(s2.field_model, Vector2i(9, 10)):
		check(e.type != "trigger")
	eq(s2.state, &"field")
	check(s2.battle_model == null)
	_free(pair2)
	_restore()


func test_cistern_job_fade_is_black_at_30_and_dusk_loads_then() -> void:
	# QC-055 / bible e18f9603 L4499. The expected 30 is locked here, not taken from
	# the constant, so a hard cut or a shortened fade fails.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.field_model.cell = Vector2i(11, 10)
	s.field_model.facing = &"up"
	var ev: Array = s.field_model.tick({"confirm": true})
	s._talk(ev[0].npc)
	var n := 0
	while s.state == &"text" and n < 8:
		_advance_box(s)
		n += 1
	eq(s.state, &"fade")
	var start_cell: Vector2i = s.field_model.cell
	eq(_fade_alpha(s), 0.0)
	for i in 29:
		s._tick_story_fade()
		eq(int(s.event_flags.get("ch1_dusk", 0)), 0, "not dusk at tick %d" % (i + 1))
		eq(s.field_model.cell, start_cell, "dusk map not loaded at tick %d" % (i + 1))
		check(_fade_alpha(s) < 1.0, "not yet black at tick %d" % (i + 1))
	s._tick_story_fade()
	eq(_fade_alpha(s), 1.0, "screen is black at frame 30")
	eq(int(s.event_flags.get("ch1_dusk", 0)), 1)
	eq(s.field_model.cell, Vector2i(7, 12))
	eq(s.field_model.map.tile_palette_for(s.event_flags), "tamar_town_dusk")
	eq(s._story_fade_phase, &"in")
	eq(_fade_alpha(s), 1.0, "still black at the start of the fade-in")
	for i in 29:
		s._tick_story_fade()
		eq(s._story_fade_phase, &"in", "fade-in still running at tick %d" % (i + 1))
		check(_fade_alpha(s) > 0.0, "fade-in not finished at tick %d" % (i + 1))
	s._tick_story_fade()
	eq(s._story_fade_phase, &"")
	eq(_fade_alpha(s), -1.0, "fade rect is gone after 30 fade-in frames")
	_free(pair)
	_restore()
