extends TestCase
## M1-35: night_road map, shrine trigger, first save, flag on disk, SG-21 after
## a win with no save, SYS_DATA_ERROR_01 in a release build.

const ROOT := "user://test_tmp/m1_35_night_road"

const LOCKED := {
	"res://assets/art/palettes/kesh/night_road.hex":
		"f043d58d9c2a5fb3334b35c49f095167883078e1bca2e6e740a9459a5fcf196a",
	"res://assets/art/palettes/shared/mist_gray_ramp_dim.hex":
		"013d4e7fe2c6665a1bce9057f40c45504cb7868b6d69f64b495fb5fdaec43196",
}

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

func _session(map_id: String = "night_road") -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.suppress_quit = true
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

func _advance_all(s: PlaySession, limit: int = 24) -> PackedStringArray:
	var keys := PackedStringArray()
	var n := 0
	while s.state == &"text" and n < limit:
		var mode := String(s.text.model.current().get("mode", ""))
		if mode == "choice":
			break
		var k := _key(s)
		if k != "" and (keys.is_empty() or keys[keys.size() - 1] != k):
			keys.append(k)
		_advance_box(s)
		n += 1
	return keys

func _tick_fade(s: PlaySession) -> void:
	for i in range(PlaySession.NIGHT_ROAD_FADE_FRAMES * 2 + 4):
		s._physics_process(0.0)

func test_night_road_art_is_hash_locked() -> void:
	for path in LOCKED:
		eq(FieldView.palette_hex_error(path), "", path)
		eq(FileAccess.get_sha256(path), String(LOCKED[path]), path)
		eq(String(FieldView.LOCKED_HEX[path]), String(LOCKED[path]), path)
	eq(FieldView.LOCKED_HEX["res://assets/art/palettes/kesh/tamar_town_dusk.hex"],
		"7b21484d9166c443ce40ae558db019c6c01a9d29a271ab4ea530fd04fe66d6af")

func test_night_road_layout_shrine_mist_and_spawn() -> void:
	var m := FieldMap.load_map("night_road")
	eq(m.size, Vector2i(48, 14))
	eq(m.start_cell, Vector2i(3, 8))
	eq(String(m.start_facing), "left")
	eq(m.tile_palette, "night_road")
	eq(m.mist_palette, "mist_gray_ramp_dim")
	# West end and dunes are solid; the road is open.
	check(m.blocked(Vector2i(0, 8), {}), "west dune blocks x=0")
	check(not m.blocked(Vector2i(3, 8), {}), "spawn is walkable")
	check(not m.blocked(Vector2i(40, 8), {}), "trigger column is walkable")
	check(m.blocked(Vector2i(42, 6), {}), "shrine front is solid")
	eq(m.object_at(Vector2i(42, 5)), "shrine_tl")
	eq(m.object_at(Vector2i(43, 5)), "shrine_tr")
	eq(m.object_at(Vector2i(42, 6)), "shrine_bl")
	eq(m.object_at(Vector2i(43, 6)), "shrine_br")
	check(m.is_shrine_face(Vector2i(42, 6)))
	check(m.is_shrine_face(Vector2i(43, 6)))
	check(not m.is_shrine_face(Vector2i(42, 5)))
	# Mist cores span the road so they cannot be walked around.
	var cores := 0
	for x in range(48):
		for y in range(14):
			if m.is_mist_core(Vector2i(x, y)):
				cores += 1
				check(y >= 6 and y <= 9, "core at %s is on the road" % Vector2i(x, y))
				check((x >= 14 and x <= 17) or (x >= 27 and x <= 30), "core x %d" % x)
	eq(cores, 32)
	# Edges are visual only.
	check(m.mist_at(Vector2i(13, 8)).begins_with("mist_edge"))
	check(not m.is_mist_core(Vector2i(13, 8)))
	# Sprite palettes: Edric + Tobin = 2 of 8.
	eq(m.palette_cap_error("night_road", m.npcs), "")
	eq(m.sprite_palettes(m.npcs).size(), 2)
	var tobin := m.npc_at(Vector2i(1, 8), {})
	eq(String(tobin.get("id", "")), "TOBIN")
	eq(m.npc_facing(tobin, {}), "right")
	eq(m.npc_facing(tobin, {"ch1_contract_seen": 1}), "left")
	var trig := m.trigger_at(Vector2i(40, 8), {})
	eq(String(trig.get("id", "")), "SHRINE_SCENE_A")
	eq(String(trig.get("kind", "")), "scene_shrine")
	check(m.trigger_at(Vector2i(40, 8), {"ch1_shrine_scene_a_done": 1}).is_empty())
	# East edge stays solid in M1, even after the shrine (bible b90b0726 L4496).
	for y in range(6, 10):
		check(m.blocked(Vector2i(47, y), {}), "east edge solid before the shrine y=%d" % y)
		check(m.blocked(Vector2i(47, y), {"ch1_shrine_scene_a_done": 1}), "east edge solid after the shrine y=%d" % y)

func test_fade_from_tamar_lands_on_night_road_west() -> void:
	eq(PlaySession.NIGHT_ROAD_FADE_FRAMES, 30, "fade is locked at 30 f (bible b90b0726 L4496)")
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s._try_enter_night_road()
	eq(s.state, &"fade")
	_tick_fade(s)
	eq(s.field_model.map.id, "night_road")
	eq(s.field_model.cell, Vector2i(3, 8))
	eq(String(s.field_model.facing), "left")
	eq(_key(s), "CH1_CONTRACT_01")
	_free(pair)
	_restore()

func test_contract_auto_scene_then_tobin_faces_west_and_repeats_the_line() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	eq(_key(s), "CH1_CONTRACT_01")
	var keys := _advance_all(s)
	check("CH1_CONTRACT_05" in keys)
	eq(int(s.event_flags.get("ch1_contract_seen", 0)), 1)
	eq(s.state, &"field")
	var tobin := s.field_model.map.npc_at(Vector2i(1, 8), s.event_flags)
	eq(s.field_model.map.npc_facing(tobin, s.event_flags), "left")
	s._talk(tobin)
	eq(_key(s), "CH1_CONTRACT_03")
	_advance_box(s)
	eq(s.state, &"field")
	_free(pair)
	_restore()

func test_shrine_trigger_plays_scene_then_first_save_and_writes_the_flag() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s.event_flags["ch1_dusk"] = 1
	s.field_model.flags = s.event_flags
	s.field_model.cell = Vector2i(40, 8)
	s.field_model.facing = &"up"
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags))
	eq(String(s.field_model.facing), "up")
	var keys := _advance_all(s, 16)
	check("CH1_SCENE_A_SHRINE_01" in keys)
	check("CH1_SCENE_A_SHRINE_10" in keys)
	eq(_key(s), "CH1_FIRST_SAVE_01")
	eq(int(s.event_flags.get("ch1_shrine_scene_a_done", 0)), 1)
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	eq(_key(s), "SAVE_DONE_01")
	_advance_box(s)
	eq(s.state, &"field")
	var slot := String(_gs().newest_manual_slot())
	check(slot != "")
	var r: Dictionary = _gs().read(slot)
	check(r.get("ok", false), r.get("error", ""))
	eq(int(r.data.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1, "flag reaches disk through the shrine save")
	eq(String(r.data.get("map", "")), "night_road")
	_free(pair)
	_restore()

func test_shrine_load_keeps_flag_and_warden_tile_inert() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_warden_down"] = 1
	s.field_model.flags = s.event_flags
	s.field_model.cell = Vector2i(40, 8)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags))
	_advance_all(s, 16)
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	_advance_box(s)
	_free(pair)
	# Boot from the slot (SG-26 step 2).
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s2 := PlaySession.new()
	world.add_child(s2)
	s2.audio_on = false
	s2.suppress_quit = true
	s2.start(world, null, 7, "")
	eq(int(s2.event_flags.get(PlaySession.WARDEN_WON_FLAG, 0)), 1)
	s2._load_field("TAMAR_DEV", Vector2i(8, 10), "right")
	s2._enter_field(false, false)
	s2.field_model.flags = s2.event_flags
	check(s2.field_model.map.trigger_at(Vector2i(9, 10), s2.event_flags).is_empty(), "[9,10] inert after shrine load")
	s2.free()
	world.free()
	_restore()

func test_later_save_opens_from_the_shrine_front() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s.event_flags["ch1_shrine_scene_a_done"] = 1
	s.event_flags["ch1_first_save_seen"] = 1
	s.field_model.flags = s.event_flags
	s.field_model.cell = Vector2i(42, 7)
	s.field_model.facing = &"up"
	s.field_model.moving = false
	var ev := s.field_model.tick({"confirm": true})
	var kinds := PackedStringArray()
	for e in ev:
		kinds.append(String(e.type))
	check("shrine" in kinds, "CONFIRM facing the front face opens the shrine")
	s._on_trigger({"id": "FACE", "kind": "shrine", "formation": "", "beats": [], "set_flag": "", "seen_flag": ""})
	# Use the event path the field tick would take.
	if int(s.event_flags.get("ch1_shrine_scene_a_done", 0)) != 0:
		# already opened by a second path if we also call open; just check prompt.
		pass
	# Fresh confirm path:
	if s.state != &"text":
		s.open_shrine_save()
	eq(_key(s), "SAVE_PROMPT_01")
	_free(pair)
	_restore()

func test_sg21_after_win_with_no_save_shows_return_to_title() -> void:
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s._load_field("TAMAR_DEV", Vector2i(8, 11), "up")
	s._enter_field()
	s._battle("WARDEN_FIGHT")
	check(_gs().has_checkpoint())
	s.last_result = BattleModel.Result.WIN
	s._return_from_battle()
	_advance_all(s, 8)
	_tick_fade(s)
	check(not _gs().has_checkpoint())
	eq(_gs().newest_manual_slot(), "")
	var keys := s._wipe_menu_keys()
	eq(keys, PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD, PlaySession.WIPE_TITLE]))
	check(not s._wipe_choice_enabled(PlaySession.WIPE_WAKE))
	check(not s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	check(s._wipe_choice_enabled(PlaySession.WIPE_TITLE))
	eq(s._wipe_menu_default_cursor(keys), 2)
	# An empty wipe menu is never valid.
	check(keys.size() >= 3)
	# After a shrine save, LOAD SAVE goes live and row 3 is hidden.
	s.event_flags["ch1_first_save_seen"] = 1
	s.open_shrine_save()
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	if s.state == &"text":
		_advance_box(s)
	if s.state == &"text":
		_advance_box(s)
	check(_gs().newest_manual_slot() != "")
	var keys2 := s._wipe_menu_keys()
	eq(keys2, PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD]))
	check(s._wipe_choice_enabled(PlaySession.WIPE_LOAD))
	check(not s._wipe_choice_enabled(PlaySession.WIPE_WAKE))
	eq(s._wipe_menu_default_cursor(keys2), 1, "after a shrine save the cursor opens on LOAD SAVE")
	_free(pair)
	_restore()

func test_sys_data_error_in_release_hides_the_map_and_quits_without_writing() -> void:
	_install()
	var before: Dictionary = {}
	var gs := _gs()
	# Snapshot device files in the isolated backend.
	var root := ROOT
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.inject_locked_path = "res://assets/art/palettes/kesh/does_not_exist.hex"
	s.suppress_quit = true
	s.data_error_quit = false
	var before_slots: PackedStringArray = _gs().list_slots()
	s._load_field("night_road", Vector2i(3, 8), "left")
	eq(_key(s), "SYS_DATA_ERROR_01")
	check(s.field_view != null)
	check(not s.field_view.visible, "the map is not shown")
	eq(s.field_view.data_error != "", true)
	# Confirming quits; device files stay untouched.
	_advance_box(s)
	eq(s.data_error_quit, true)
	eq(_gs().list_slots(), before_slots, "device files stay untouched")
	check(not _gs().has_checkpoint())
	eq(String(DataTables.row("res://data/text/strings_en.csv", "SYS_DATA_ERROR_01").status), "PLACEHOLDER")
	_free(pair)
	_restore()

func test_whispers_fire_only_on_mist_cores() -> void:
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s._whisper_gap_left = 0
	# Force the 1-in-8 roll by retrying a core step with a fresh gap.
	var heard := ""
	for i in 64:
		s._whisper_gap_left = 0
		s._maybe_whisper(Vector2i(15, 8))
		if s.state == &"text":
			heard = _key(s)
			break
	check(heard.begins_with("WHISPER_KESH_"), "rolled a Kesh whisper on a core, got %s" % heard)
	_advance_box(s)
	for i in 64:
		s._whisper_gap_left = 0
		s._maybe_whisper(Vector2i(13, 8))  # edge, visual only
		eq(s.state, &"field", "edges do not roll whispers")
	s._whisper_gap_left = 0
	s._maybe_whisper(Vector2i(3, 8))  # clear road
	eq(s.state, &"field")
	_free(pair)
	_restore()

func test_m1_35_table_sources_follow_schema() -> void:
	# BIBLE rows need an Lnnn cite. PLACEHOLDER source is "none",
	# "Pass12-PROPOSED Lnnn", or "bible <8-hex> Lnnn" (bible b90b0726 L4496).
	# L1416 is the night_road map brief. SYS_DATA_ERROR_01 cites 8dd1a6aa L4495.
	var maps := CsvTable.load_file("res://data/maps/field_maps.csv")
	var map_errs := DataValidator.validate_table(maps, Schemas.TABLES["res://data/maps/field_maps.csv"])
	eq(map_errs.size(), 0, ",".join(map_errs))
	var row: Dictionary = DataTables.row("res://data/maps/field_maps.csv", "night_road")
	eq(String(row.status), "BIBLE")
	var bible_re := RegEx.new()
	eq(bible_re.compile(Schemas.BIBLE_SOURCE_RE), OK)
	check(bible_re.search(String(row.source)) != null, "night_road source needs Lnnn: %s" % row.source)
	check("L1416" in String(row.source))

	var strings := CsvTable.load_file("res://data/text/strings_en.csv")
	var str_errs := DataValidator.validate_table(strings, Schemas.TABLES["res://data/text/strings_en.csv"])
	eq(str_errs.size(), 0, ",".join(str_errs))
	var err: Dictionary = DataTables.row("res://data/text/strings_en.csv", "SYS_DATA_ERROR_01")
	eq(String(err.status), "PLACEHOLDER")
	eq(String(err.source), "bible 8dd1a6aa L4495")
	var cite_re := RegEx.new()
	eq(cite_re.compile(Schemas.BIBLE_CITE_SOURCE_RE), OK)
	check(cite_re.search(String(err.source)) != null, "SYS_DATA_ERROR_01 source %s" % err.source)
	# That row must not use Pass12-PROPOSED, a bare Lnnn, or free text.
	for bad in ["Pass12-PROPOSED L4495", "L4495", "bible 8dd1a6aa L4495 (note)"]:
		check(cite_re.search(bad) == null, "rejected on SYS_DATA_ERROR_01: %s" % bad)

func test_stepping_onto_the_shrine_column_opens_the_first_shrine_box() -> void:
	# Playtest contract: landing on x 40 must leave CH1_SCENE_A_SHRINE_01 up
	# with the spent flag still clear, so shrine_scene can drive the boxes.
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s.field_model.flags = s.event_flags
	s.field_model.cell = Vector2i(39, 8)
	s.field_model.facing = &"right"
	s.field_model.moving = false
	s.field_model.move_frame = 0
	eq(int(s.event_flags.get("ch1_shrine_scene_a_done", 0)), 0)
	var ev: Array = []
	var seen := false
	for i in s.field_model.walk_frames + 4:
		# cell is set to the destination at the start of a step (same as the playtest walker).
		var hold := s.field_model.cell.x < 40
		ev = s.field_model.tick({"right": hold})
		for e in ev:
			if String(e.get("type", "")) == "trigger":
				s._on_trigger(e.trigger)
				seen = true
		if seen and not s.field_model.moving:
			break
	eq(s.field_model.cell, Vector2i(40, 8))
	check(seen, "the x 40 column trigger fired")
	eq(_key(s), "CH1_SCENE_A_SHRINE_01")
	eq(int(s.event_flags.get("ch1_shrine_scene_a_done", 0)), 0, "flag is set when the boxes close, not on landing")
	eq(int(s.event_flags.get("ch1_first_save_seen", 0)), 0)
	_free(pair)
	_restore()


func _east_edge_solid(s: PlaySession) -> bool:
	if s.field_model == null:
		return false
	for y in range(6, 10):
		if not s.field_model.map.blocked(Vector2i(47, y), s.event_flags):
			return false
	return true


func test_east_exit_stays_solid_after_shrine_save_and_boot() -> void:
	# PLACEHOLDER until loc 9 (bible b90b0726 L4496): the x 47 edge stays
	# solid after the shrine trigger, after the first save, and after a slot boot.
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	_advance_all(s)
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s.event_flags["ch1_dusk"] = 1
	s.field_model.flags = s.event_flags
	check(_east_edge_solid(s), "solid before the shrine")
	s.field_model.cell = Vector2i(40, 8)
	s.field_model.facing = &"up"
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags))
	_advance_all(s, 16)
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	_advance_box(s)
	eq(s.state, &"field")
	eq(int(s.event_flags.get("ch1_shrine_scene_a_done", 0)), 1)
	check(_east_edge_solid(s), "solid after the shrine save")
	s.field_model.cell = Vector2i(46, 8)
	s.field_model.facing = &"right"
	s.field_model.moving = false
	s.field_model.move_frame = 0
	s.field_model.flags = s.event_flags
	var ev: Array = s.field_model.tick({"right": true})
	var kinds := PackedStringArray()
	for e in ev:
		kinds.append(String(e.get("type", "")))
	check("bump" in kinds, "stepping east at x 46 bumps, ev=%s" % ev)
	check(not ("exit" in kinds), "exit must not fire")
	eq(s.field_model.cell, Vector2i(46, 8))
	_free(pair)
	# Boot from slot_001.
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s2 := PlaySession.new()
	world.add_child(s2)
	s2.audio_on = false
	s2.suppress_quit = true
	s2.start(world, null, 7, "")
	eq(s2.field_model.map.id, "night_road")
	eq(int(s2.event_flags.get("ch1_shrine_scene_a_done", 0)), 1)
	check(_east_edge_solid(s2), "solid after a boot from the shrine slot")
	s2.field_model.cell = Vector2i(46, 8)
	s2.field_model.facing = &"right"
	s2.field_model.moving = false
	s2.field_model.move_frame = 0
	s2.field_model.flags = s2.event_flags
	ev = s2.field_model.tick({"right": true})
	kinds = PackedStringArray()
	for e in ev:
		kinds.append(String(e.get("type", "")))
	check("bump" in kinds, "boot walk bumps, ev=%s" % ev)
	eq(s2.field_model.cell, Vector2i(46, 8))
	s2.free()
	world.free()
	_restore()


func _map_id(s: PlaySession) -> String:
	if s.field_model == null or s.field_model.map == null:
		return ""
	return String(s.field_model.map.id)


func _fade_alpha(s: PlaySession) -> float:
	if s._screen_fade == null or not is_instance_valid(s._screen_fade):
		return -1.0
	return float(s._screen_fade.alpha)


func test_go_dont_look_back_fade_out_is_black_at_30() -> void:
	# Real fade path (bible 12f9ee20 L4496). The expected 30 is locked in this
	# test, not taken from the constant, so shortening or skipping the fade fails.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s._try_enter_night_road()
	eq(s.state, &"fade")
	eq(_map_id(s), "TAMAR_DEV")
	eq(_fade_alpha(s), 0.0)
	for i in range(29):
		s._tick_story_fade()
		check(_map_id(s) != "night_road", "night_road must not load before frame 30 (tick %d)" % (i + 1))
		check(_fade_alpha(s) < 1.0, "not yet black at tick %d alpha=%s" % [i + 1, _fade_alpha(s)])
	s._tick_story_fade()
	eq(_fade_alpha(s), 1.0, "screen is black at frame 30")
	eq(_map_id(s), "night_road")
	eq(s.field_model.cell, Vector2i(3, 8))
	eq(String(s.field_model.facing), "left")
	_free(pair)
	_restore()


func test_night_road_arrival_fades_in_over_30_frames() -> void:
	# SG-40 (bible 12f9ee20 L4497): fade-in is locked at 30 f and tested where used.
	_install()
	var pair := _session("TAMAR_DEV")
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.event_flags["ch1_dusk_scene_a_seen"] = 1
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s._try_enter_night_road()
	for i in range(30):
		s._tick_story_fade()
	eq(_map_id(s), "night_road")
	eq(s._story_fade_phase, &"in")
	eq(_fade_alpha(s), 1.0, "still black at the start of the fade-in")
	for i in range(29):
		s._tick_story_fade()
		eq(s._story_fade_phase, &"in", "fade-in still running at tick %d" % (i + 1))
		check(_fade_alpha(s) > 0.0, "fade-in not finished at tick %d" % (i + 1))
	s._tick_story_fade()
	eq(s._story_fade_phase, &"")
	eq(_fade_alpha(s), -1.0, "fade rect is gone after 30 fade-in frames")
	_free(pair)
	_restore()


func test_wipe_cursor_opens_on_load_save_after_shrine_and_greyed_confirm_is_error_only() -> void:
	# SG-39 (bible 12f9ee20 L4497).
	_install()
	var pair := _session("night_road")
	var s: PlaySession = pair[1]
	s.audio_on = true
	_advance_all(s)
	s.event_flags[PlaySession.WARDEN_WON_FLAG] = 1
	s.event_flags["ch1_dusk"] = 1
	s.field_model.flags = s.event_flags
	s.field_model.cell = Vector2i(40, 8)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(40, 8), s.event_flags))
	_advance_all(s, 16)
	s.text.model.choice_cursor = 0
	s.text.model._pick()
	s._on_text_done(s.text.model.choices)
	_advance_box(s)
	check(_gs().newest_manual_slot() != "")
	s._skip_pre_boss_checkpoint = true
	s._battle("WARDEN_FIGHT")
	s._on_battle_done(BattleModel.Result.LOSE)
	var keys := s._wipe_menu_keys()
	eq(keys, PackedStringArray([PlaySession.WIPE_WAKE, PlaySession.WIPE_LOAD]))
	eq(s.battle_view.result_cursor, 1, "opens on LOAD SAVE")
	eq(s._wipe_menu_default_cursor(keys), 1)
	var ga := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameAudio")
	if ga:
		ga.last_sfx = ""
	s.battle_view.result_cursor = 0
	var before_slot := String(_gs().newest_manual_slot())
	check(not s._confirm_wipe_at_cursor(), "greyed confirm is refused")
	if ga:
		eq(String(ga.last_sfx), "SFX_ERROR")
	eq(String(s.result_choice), "", "greyed confirm does not pick a wipe choice")
	eq(String(_gs().newest_manual_slot()), before_slot, "no save is loaded")
	check(s.battle_view != null, "still on the wipe menu")
	eq(s.battle_view.result_cursor, 0, "cursor stays on the greyed row")
	_free(pair)
	_restore()
