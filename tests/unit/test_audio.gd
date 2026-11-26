extends TestCase
## M1-22/M1-23 audio import: M10 (rev 2b), M16, M30, M31 (Pass 10 §3/§4; decisions log 2026-11-26).

const LEN := {"M10": 1329264, "M16": 1843200, "M30": 1819008, "M31": 1975104, "M20": 2304000}

func test_every_stem_is_48k_exact_length_and_loops_from_0_no_lead_in() -> void:
	for id in LEN:
		var c := MusicCue.load_cue(id)
		eq(c.loop_samples(), LEN[id], id)
		eq(c.sample_rate(), 48000, id)
		eq(int(c.cue.loop.start_sample), 0, id)
		eq(int(c.cue.loop.lead_in_samples), 0, id)
		for f in c.files:
			var s: AudioStreamOggVorbis = load(c.dir + f)
			check(s != null, f)
			if s == null:
				continue
			check(s.loop, f + " loops")
			eq(s.loop_offset, 0.0, f + " loop start 0")
			eq(int(round(s.get_length() * 48000.0)), LEN[id], f + " length")
		check(not FileAccess.file_exists(c.dir + id + "_mix.ogg"), id + " review mix not imported")

## INDEX.md: V3 must be rev2b/M10_V3_bass.ogg, never the rev 2 copy in handoff assets/.
func test_m10_v3_is_rev2b() -> void:
	var md5 := FileAccess.get_md5("res://assets/audio/music/M10/M10_V3_bass.ogg")
	eq(md5, "c58e5ea0b0dcb0478aa4d25a253986cf", "rev2b/M10_V3_bass.ogg")
	check(md5 != "9c0855d8ea57d493e3f1e2a0679739d0" and md5 != "", "not the rev 2 bass")

func test_m10_region_states() -> void:
	var c := MusicCue.load_cue("M10")
	var s := c.build()
	eq(s.stream_count, 8)
	var lead := c.keys.find("V1_lead")
	var fad := c.keys.find("V1_lead_fading")
	var fresh := c.volumes_for("Fresh")
	eq([fresh[lead], fresh[fad]], [0.0, MusicCue.MUTE_DB], "Fresh: normal lead only")
	var fading := c.volumes_for("Fading")
	eq([fading[lead], fading[fad]], [MusicCue.MUTE_DB, 0.0], "Fading: resting lead")
	for k in ["V2_harmony", "V6_pad1", "V7_pad2"]:
		eq(fading[c.keys.find(k)], MusicCue.MUTE_DB, "Fading drops " + k)
	eq(c.volumes_for("Restored"), fresh, "M10 Restored = Fresh (cue.json, SL D4)")
	check(c.must_not_play("Gone"))
	c.apply_state(s, "Fading")
	eq(s.get_sync_stream_volume(fad), 0.0)

func test_m16_town_states_per_map_flag() -> void:
	var c := MusicCue.load_cue("M16")
	eq(DataTables.row("res://data/audio/location_music.csv", "TAMAR").cue, "M16")
	var row := DataTables.row(MusicCue.FLAGS, "TAMAR_MIST_FLAG")
	eq([row.location, row.status], ["tamar", "PLACEHOLDER"])
	var parts := String(row.flag).split(":")
	for v in 4:
		eq(c.state_for({parts[0]: {parts[1]: v}}, "tamar"), MusicCue.STATES[v])
	eq(c.stems_on("Fading"), ["V1_lead_fading", "V3_bass"], "Harmony out, resting lead")
	eq(c.stems_on("Restored"), c.stems_on("Fresh"), "Restored uses Fresh until the post-M1 stem (PLACEHOLDER)")
	eq(DataTables.row(MusicCue.RULES, "M16_RESTORED_AS_FRESH").status, "PLACEHOLDER")
	check(c.must_not_play("Gone"), "must_not_play_when Gone, mapped through data")
	eq(c.stems_on("Gone"), [])

func test_gone_stops_music_and_plays_wind_on_sfx_bus() -> void:
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	ga.play_location("tamar", {"town_text": {"TAMAR": 0}})
	eq(ga.cue.id, "M16")
	eq(ga.state, "Fresh")
	eq(ga.ambience_id(), "", "no wind while the town plays")
	ga.set_state_from_save({"town_text": {"TAMAR": 2}})
	eq(ga.state, "Gone")
	check(not ga.player.playing, "no M16 stems in Gone")
	eq(ga.ambience_id(), "AMB_WIND_GONE")
	eq(String(ga.ambience.bus), "SFX")
	check(ga.ambience.playing, "wind loop playing")
	eq(DataTables.row("res://data/audio/sfx.csv", "AMB_WIND_GONE").status, "BIBLE", "cleared L4356")
	ga.set_state_from_save({"town_text": {"TAMAR": 3}})
	eq(ga.ambience_id(), "", "wind fades out when music returns")
	ga.stop()
	ga.queue_free()

func test_battle_cues_mods() -> void:
	eq(MusicCue.battle_music("ROAD_A"), {"cue": "M30", "mods": []})
	eq(MusicCue.battle_music("WARDEN_FIGHT").cue, "M31")
	eq(MusicCue.battle_music("WARDEN_FIGHT").mods, ["bell_boss"], "Warden: bell-B by encounter data")
	var m30 := MusicCue.load_cue("M30")
	eq(m30.states(), PackedStringArray(["Default", "MistTile"]))
	check(not ("Fading" in m30.states()), "M30 ignores region Fading")
	var mist := m30.mods_for({"battle": {"on_mist_tile": 1}})
	eq(mist, ["mist_tile"])
	eq(m30.stems_on("Default", mist), ["V1_lead", "V3_bass", "V4_perc", "V5_bell"], "V2 drops on Mist tiles")
	eq(m30.stems_on("Default", mist), m30.cue.states.MistTile, "same as the Composer's MistTile list")
	var m31 := MusicCue.load_cue("M31")
	var on := m31.stems_on("Default", ["bell_boss"])
	check("V5_bell_B" in on and not ("V5_bell" in on), "bell-B replaces V5")
	eq(on, m31.cue.states.BellBoss, "matches the Composer's BellBoss list")
	eq(m31.stems_on("Default", ["mist_tile"]), m31.cue.states.MistTile, "matches the Composer's MistTile list")
	eq(m31.states(), PackedStringArray(["Default", "MistTile", "BellBoss"]))
	var both := m31.stems_on("Default", ["bell_boss", "mist_tile"])
	check(not ("V2_harmony" in both) and "V5_bell_B" in both)
	eq(m31.stems_on("Default").size(), 8, "all 8 voices")

func test_music_on_own_bus_levels_are_placeholder_data() -> void:
	check(AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0)
	for id in ["MUSIC_BUS_DB", "SFX_BUS_DB"]:
		eq(DataTables.row("res://data/audio/bus_levels.csv", id).status, "PLACEHOLDER", id)
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	eq(String(ga.player.bus), "Music")
	eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")),
		float(DataTables.row("res://data/audio/bus_levels.csv", "MUSIC_BUS_DB").db))
	ga.queue_free()

## Every imported file matches the hash recorded at import (assets/audio/import_manifest.md5);
## M31 is the re-render with the bell-B toll 6.6 dB under the lead (Composer, 2026-11-26).
func test_import_manifest_hashes() -> void:
	var f := FileAccess.open("res://assets/audio/import_manifest.md5", FileAccess.READ)
	var n := 0
	while not f.eof_reached():
		var l := f.get_line().strip_edges()
		if l.is_empty() or l.begins_with("#"):
			continue
		var parts := l.split("  ", false, 1)
		eq(FileAccess.get_md5("res://" + parts[1]), parts[0], parts[1])
		n += 1
	check(n >= 25, "manifest lists every music stem, cue and the bell")
	check(not FileAccess.get_file_as_string("res://assets/audio/import_manifest.md5").contains("/M20/"), "M20 rev 2b is PLACEHOLDER (REVIEW): not hash-locked")

## M20 -> M43 is a hard cut on the bell (SL 2026-11-26 Q2). M43 isn't delivered, so the
## mechanism is tested on delivered cues and the M20 row is checked as data.
func test_hard_cut_transition() -> void:
	var t := DataTables.row("res://data/audio/music_transitions.csv", "M20_TO_M43")
	eq([t.from, t.to, t.type, t.status], ["M20", "M43", "hard_cut", "BIBLE"])
	eq(DataTables.row(MusicCue.FLAGS, "M20_M43_CUT_FLAG").status, "PLACEHOLDER", "trigger flag name")
	var ga = load("res://src/audio/game_audio.gd").new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ga)
	ga.play_cue("M10", "Fresh")
	var old_stream = ga.player.stream
	ga.hard_cut("M16", "Fresh")
	eq(ga.cue.id, "M16")
	check(ga.player.stream != old_stream, "old cue's stream is gone at once (no tail)")
	check(ga.player.playing, "new cue playing in the same call")
	eq(ga.player.volume_db, 0.0, "no fade-in")
	check(ga.player.get_playback_position() < 0.01, "starts on the strike from sample 0 (within one mix chunk)")
	eq(ga.get_child_count(), 3, "one music player, ambience, and one-shot SFX (no crossfade pair)")
	ga.stop()
	ga.queue_free()

func test_m20_mist_rules_are_data() -> void:
	eq(DataTables.row(MusicCue.RULES, "M20_MUST_NOT_PLAY_GONE").value, "must_not_play")
	eq(DataTables.row(MusicCue.RULES, "M20_FADING_LEAD_REST").status, "PLACEHOLDER", "Fading lead-rest stems not delivered")
	eq(DataTables.row("res://data/audio/location_music.csv", "CISTERN").cue, "M20")
	eq(DataTables.row(MusicCue.FLAGS, "CISTERN_CH1_FRESH_ONLY").flag, "const:0", "Ch 1 cistern Fresh only")
	var c := MusicCue.load_cue("M20")
	eq(c.state_for({}, "cistern"), "Fresh")
	eq(c.stems_on("Fresh"), ["V1_lead", "V3_bass", "V4_perc", "V6_drone", "V7_sub"])
	check(c.must_not_play("Gone"), "Gone: silence + amb_wind_gone")

## M20 rev 2 is imported as a PLACEHOLDER (composition cleared; >250 Hz fix pending) and rev 1
## (handoff/composer/M20/rev1/) is never imported.
func test_m20_rev2b_placeholder_not_rev1_or_rev2() -> void:
	var row := DataTables.row("res://data/audio/cues.csv", "M20")
	eq([row.rev, row.hash_locked, row.status], ["rev2b", "0", "PLACEHOLDER"])
	const REV2 := ["35ea701902da9c843b58251a2bc9952b", "21f9cb316c717b0c859ea880d77e9e40", "2416b6b7b138f5616edd408ae2408c51", "ee02e6c15a21d4abc2cdd8c089bcc7bd", "3403ce38edc0da2dba28130b29ec3ce2", "7b792ed6cba0f6262da28ccf3606f459"]
	var c := MusicCue.load_cue("M20")
	eq(c.files, PackedStringArray(["M20_V1_lead.ogg", "M20_V3_bass.ogg", "M20_V4_perc.ogg", "M20_V6_drone.ogg", "M20_V7_sub.ogg"]))
	const REV1 := ["dd815158e04742a5976edccccb3ce04b", "020e8d9a199437cfd57b41173640787f", "9ac0d2e78e743986293d7fefafdaa930", "2e0dc9bb4045024ddf5454ada6f15f4b"]
	for f in c.files:
		check(not (FileAccess.get_md5(c.dir + f) in REV1), f + " is not rev 1")
		check(not (FileAccess.get_md5(c.dir + f) in REV2), f + " is not the rev 2 A/B copy")
	check(not FileAccess.file_exists(c.dir + "M20_mix.ogg"), "review mix not imported")
	for id in ["M10", "M16", "M30", "M31"]:
		eq(DataTables.row("res://data/audio/cues.csv", id).hash_locked, "1", id)

## M40 Victory / M41 Fallen (SL cleared, bible fc244dc6): one-shots, loop null, no lead-in, exact lengths.
func test_jingles_one_shot_exact_length() -> void:
	for id in {"M40": 194157, "M41": 812325}:
		var n: int = {"M40": 194157, "M41": 812325}[id]
		var c := MusicCue.load_cue(id)
		check(c.is_one_shot(), id + " one-shot")
		eq(c.loop_samples(), n, id)
		eq(c.sample_rate(), 48000, id)
		for f in c.files:
			var s: AudioStreamOggVorbis = load(c.dir + f)
			check(s != null, f)
			if s == null:
				continue
			check(not s.loop, f + " does not loop")
			eq(int(round(s.get_length() * 48000.0)), n, f + " length")
		check(not FileAccess.file_exists(c.dir + id + "_mix.ogg"), id + " review mix not imported")

func test_jingle_events_and_m40_states() -> void:
	eq(MusicCue.jingle_for("BATTLE_WIN"), "M40")
	eq(MusicCue.jingle_for("GAME_OVER"), "M41")
	var c := MusicCue.load_cue("M40")
	eq(c.flag_state({}), "Default")
	eq(c.flag_state({"story": {"reveal_seen": 1}}), "PostReveal", "PostReveal flag (PLACEHOLDER name)")
	var on: Array = c.stems_on("Default")
	eq(on.size(), 8)
	var mist: Array = c.stems_on("Default", c.mods_for({"battle": {"on_mist_tile": 1}}))
	check(not ("V2_harmony" in mist) and mist.size() == 7, "MistTile drops V2")
	var cut: Array = c.stems_on("PostReveal")
	check(cut.all(func(k): return String(k).ends_with("_cut")) and cut.size() == 8, "PostReveal = *_cut stems")
	var cut_mist: Array = c.stems_on("PostReveal", ["mist_tile"])
	check(not ("V2_harmony_cut" in cut_mist), "MistTile drops V2 in PostReveal too")

## M40 cue.json re-pull (bible 275f8bb5): Default / PostReveal / MistTile; MistTile drops V2 or V2_harmony_cut.
func test_m40_mist_tile_state_matches_cue_json() -> void:
	var c := MusicCue.load_cue("M40")
	check(c.cue.states.has("MistTile"), "cue.json has MistTile")
	var via_mod: Array = c.stems_on("Default", ["mist_tile"])
	var via_state: Array = c.stems_on("MistTile")
	via_mod.sort(); via_state.sort()
	eq(via_mod, via_state, "mist_tile mod == cue.json MistTile state")

## Drop-offset reader for tile_gray_sync (unwired; M43 on hold) on a fixture shaped like M43's cue.json.
func test_drop_offsets_reader() -> void:
	var c := MusicCue.new()
	c.cue = {"format": {"sample_rate": 48000}, "drop_points_48k": {
		"V2_harmony": {"bar": 7, "sample_48k": 844088}, "V8_heavy": {"bar": 3, "sample_48k": 263056},
		"V6_pad1": {"bar": 5, "sample_48k": 543590}, "V7_pad2": {"bar": 5, "sample_48k": 543590},
		"note": "ignored"}}
	var d := c.drop_offsets()
	eq(d.map(func(e): return e.key), ["V8_heavy", "V6_pad1", "V7_pad2", "V2_harmony"])
	eq(d[0].sample, 263056)
	eq(MusicCue.load_cue("M40").drop_offsets(), [], "cues without drop points")
