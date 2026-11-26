extends TestCase
## M1-22 music batch 2: M43 rev 2, amb_wind_gone, M01/M02/M07 placements (decisions log
## L4355-L4361). The title, naming, road and shrine screens are not built; these test the data
## and the music state logic they will call.

var _drops: Array = []

func _on_drop(key: String) -> void:
	_drops.append(key)

func _audio() -> Node:
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	return ga

func _free(ga: Node) -> void:
	ga.stop()
	ga.queue_free()

func test_m43_rev2_one_shot_from_root_only() -> void:
	var c := MusicCue.load_cue("M43")
	check(c.is_one_shot(), "M43 one-shot")
	eq(c.loop_samples(), 2286984, "rev 2 length (L4355)")
	eq(c.files.size(), 8)
	for f in c.files:
		var s: AudioStreamOggVorbis = load(c.dir + f)
		check(s != null and not s.loop, f + " does not loop")
		eq(int(round(s.get_length() * 48000.0)), 2286984, f)
	check(not DirAccess.dir_exists_absolute("res://assets/audio/music/M43/rev1"), "rev 1 never imported")
	eq(DataTables.row("res://data/audio/cues.csv", "M43").hash_locked, "1")

func test_m43_drop_offsets_drive_tile_gray_sync() -> void:
	var c := MusicCue.load_cue("M43")
	check(c.syncs_tile_gray(), "M43_TILE_GRAY_SYNC row")
	eq(DataTables.row(MusicCue.RULES, "M43_TILE_GRAY_SYNC").status, "PLACEHOLDER", "until the tile system ships")
	var d := c.drop_offsets()
	eq(d[0], {"key": "V8_heavy", "sample": 263056})
	eq(c.drops_between(-1, 263055), [], "nothing before bar 3")
	eq(c.drops_between(263055, 543590).map(func(x): return x.key), ["V8_heavy", "V6_pad1", "V7_pad2"])
	var ga := _audio()
	ga.tile_gray_sync.connect(_on_drop)
	ga.hard_cut("M43", "Default")
	_drops.clear()
	ga.sync_to(263055)
	eq(_drops, [])
	ga.sync_to(263056)
	eq(_drops, ["V8_heavy"], "drop fires on its sample")
	ga.sync_to(1167612)
	eq(_drops, ["V8_heavy", "V6_pad1", "V7_pad2", "V2_harmony", "V4_drums"])
	ga.sync_to(1167700)
	eq(_drops.size(), 5, "each drop fires once")
	check(not MusicCue.load_cue("M20").syncs_tile_gray(), "only cues with a sync row")
	_free(ga)

func test_m43_toll_is_in_v5_not_an_sfx() -> void:
	for r in CsvTable.load_file("res://data/audio/sfx.csv").rows:
		check(not String(r["id"]).contains("TOLL_E4") and not String(r["id"]).contains("M43"), "no separate toll SFX: " + String(r["id"]))
	check(MusicCue.load_cue("M43").keys.has("V5_bell"), "toll lives in V5")

func test_amb_wind_gone_reads_sfx_json() -> void:
	var row := DataTables.row("res://data/audio/sfx.csv", "AMB_WIND_GONE")
	eq(row.bus, "SFX")
	var m := SfxMeta.for_audio(String(row.file))
	check(m != null, "sfx.json beside the ogg")
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/sfx/amb_wind_gone.sfx.json"))
	eq(m.loop, true)
	eq(m.loop_start, int(j.loop.start_sample))
	eq(m.loop_end, int(j.loop.end_sample))
	eq(m.fade_in, float(j.fade.fade_in_seconds))
	eq(m.fade_out, float(j.fade.fade_out_seconds))
	eq(m.gain_db, float(j.level.playback_gain_db))
	var s: AudioStreamOggVorbis = load(String(row.file))
	check(s.loop, "dry loop")
	eq(int(round(s.get_length() * 48000.0)), m.loop_end)

func test_gone_town_and_gone_region_both_get_the_wind_with_json_fades() -> void:
	var ga := _audio()
	var m := SfxMeta.for_audio("res://assets/audio/sfx/amb_wind_gone.ogg")
	ga.play_location("tamar", {"town_text": {"TAMAR": 2}})
	eq(ga.ambience_id(), "AMB_WIND_GONE", "Gone town")
	eq(ga.ambience_fade_seconds, m.fade_in, "fade in from json")
	eq(ga.ambience_target_db, m.gain_db, "gain from json")
	ga.set_state("Fresh")
	eq(ga.ambience_id(), "", "Gone off")
	eq(ga.ambience_fade_seconds, m.fade_out, "fade out from json")
	ga.stop()
	ga.play_cue("M10", "Gone")
	eq(ga.ambience_id(), "AMB_WIND_GONE", "Gone overworld region")
	check(not ga.player.playing, "no region music in Gone")
	_free(ga)

func test_whispers_do_not_duck_the_wind_and_gone_has_no_breath() -> void:
	var ga := _audio()
	ga.play_cue("M10", "Gone")
	var v: float = ga.ambience.volume_db
	var t: float = ga.ambience_target_db
	ga.whisper_shown()
	eq(ga.ambience.volume_db, v)
	eq(ga.ambience_target_db, t)
	eq(DataTables.row(MusicCue.RULES, "GONE_AMBIENCE_NOT_DUCKED").status, "BIBLE")
	check(MusicCue.no_breath("Gone"), "no breath in Gone")
	check(not MusicCue.no_breath("Fresh"))
	eq(MusicCue.load_cue("M16").stems_on("Gone"), [])
	_free(ga)

func test_m01_entry_points_from_cue_json() -> void:
	eq(MusicDirector.entry_sample("M01", "title"), 0, "bar 1")
	eq(MusicDirector.entry_sample("M01", "caravan_road"), 260875, "bar 3 (L4359)")
	eq(MusicDirector.resolve("map:caravan_road"), {"op": "start", "cue": "M01", "entry_sample": 260875, "id": "ROAD_ENTRY"})

func test_title_naming_title_order_and_new_game_restart() -> void:
	var ga := _audio()
	eq(ga.music_event("screen:title"), "start")
	eq([ga.cue.id, ga.last_entry_sample], ["M01", 0])
	ga.music_event("screen:naming")
	eq([ga.cue.id, ga.last_entry_sample], ["M02", 0], "New Game starts M02 at bar 1")
	ga.music_event("back:naming")
	eq([ga.cue.id, ga.last_entry_sample, ga.last_placement], ["M01", 0, "NAMING_BACK_TO_TITLE"], "BACK cuts M02, M01 bar 1")
	ga.music_event("screen:naming")
	ga._sync_last = 99999
	eq(ga.music_event("screen:naming"), "start", "New Game always restarts M02")
	eq([ga.cue.id, ga.last_entry_sample], ["M02", 0])
	ga.stop()
	ga.music_event("resume:naming")
	eq([ga.cue.id, ga.last_entry_sample], ["M02", 0], "suspend during naming resumes M02 bar 1")
	ga.music_event("map:caravan_road")
	eq([ga.cue.id, ga.last_entry_sample], ["M01", 260875], "road enters M01 at bar 3")
	_free(ga)

func test_tutorial_fight_returns_to_m10_from_encounter_data() -> void:
	eq(MusicDirector.after_battle("ROAD_TUTORIAL", "M01"), "M10")
	eq(MusicDirector.after_battle("ROAD_A", "M10"), "M10", "other fights return to the location cue")
	eq(DataTables.row("res://data/audio/battle_return_music.csv", "ROAD_TUTORIAL").status, "BIBLE")

func test_m07_shrine_placements() -> void:
	var ga := _audio()
	eq(ga.music_event("scene_header:ch1_shrine_scene_a"), "start")
	eq([ga.cue.id, ga.last_entry_sample], ["M07", 0], "starts on the Night shrine header")
	var p: AudioStreamPlayer = ga.player
	var vol := p.volume_db
	for e in ["fx:gray_flash", "modal:save_menu", "modal:save_prompt", "modal:save_confirm", "modal:cloud_conflict"]:
		ga._sync_last = 1234
		eq(ga.music_event(e), "keep", e)
		eq(ga.cue.id, "M07", e + " no cut")
		eq(ga.player.volume_db, vol, e + " no duck")
		eq(ga._sync_last, 1234, e + " no restart")
	ga.music_event("map:caravan_road")
	eq(ga.enter_map("broken_shrine"), "start")
	eq([ga.cue.id, ga.last_entry_sample], ["M07", 0], "shrine map entry: bar 1")
	ga._sync_last = 5000
	ga.enter_map("broken_shrine")
	eq(ga._sync_last, -1, "re-entry restarts at bar 1")
	eq(MusicDirector.resolve("map_kind:save_point").cue, "M07", "save points too")
	ga.stop()
	ga.music_event("resume:shrine")
	eq([ga.cue.id, ga.last_entry_sample], ["M07", 0], "suspend at a shrine resumes M07 bar 1")
	_free(ga)

func test_new_cues_are_cleared_and_hash_locked() -> void:
	var lens := {"M01": 2504400, "M02": 2194368, "M07": 3072000}
	for id in lens:
		var c := MusicCue.load_cue(id)
		eq(c.loop_samples(), lens[id], id)
		eq(DataTables.row("res://data/audio/cues.csv", id).hash_locked, "1", id)
		for f in c.files:
			var s: AudioStreamOggVorbis = load(c.dir + f)
			check(s.loop and s.loop_offset == 0.0, f)
			eq(int(round(s.get_length() * 48000.0)), lens[id], f)
	check(MusicCue.load_cue("M07").cue.has("peak_exception"), "-4.0 dBFS peak is a per-cue exception (L4360)")

func test_m20_rev2b_placeholder_import() -> void:
	var r := DataTables.row("res://data/audio/cues.csv", "M20")
	eq([r.rev, r.hash_locked, r.status], ["rev2b", "0", "PLACEHOLDER"], "REVIEW in handoff: no hash-lock")
	check(not DirAccess.dir_exists_absolute("res://assets/audio/music/M20/rev1"), "no rev1")
	check(not DirAccess.dir_exists_absolute("res://assets/audio/music/M20/rev2"), "no rev2")
	var c := MusicCue.load_cue("M20")
	check(String(c.cue.status).begins_with("REVIEW rev 2b"), "rev 2b cue.json")
	eq(c.files.size(), 5)

func test_road_entry_is_gated_on_fight1_and_soft_loss_resumes_m01() -> void:
	var ga := _audio()
	eq(ga.enter_map("caravan_road"), "start")
	eq([ga.cue.id, ga.last_entry_sample], ["M01", 260875], "first visit: ROAD_ENTRY bar 3")
	var saved := 260875 + 48000
	ga.hard_cut("M01", ga.cue.states()[0], [], saved)
	eq(ga.last_entry_sample, saved)
	eq(ga.playback_sample() >= 0 or ga.last_entry_sample == saved, true)
	# After fight 1 is won, re-entry starts M10, never M01.
	eq(ga.enter_map("caravan_road", {"ch1_fight1_done": 1}), "start")
	eq(ga.cue.id, "M10")
	eq(ga.last_entry_sample, 0, "M10 starts at bar 1")
	# Soft loss: resume M01 at the saved pre-fight sample; no M40/M41/M10, no bar-3 restart.
	ga.resume_at("M01", saved, "Fresh")
	eq(ga.cue.id, "M01")
	eq(ga.last_entry_sample, saved, "resume position == pre-fight position")
	check(ga.last_entry_sample != 260875 or saved == 260875, "not a bar-3 restart unless that was the save")
	_free(ga)
