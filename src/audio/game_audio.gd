## Autoload: music + ambience (Pass 10 §1b, §4; Pass 11 §1). One AudioStreamPlayer (Music
## bus) plays a MusicCue's AudioStreamSynchronized; Mist-state layer switching only changes
## stem volumes. A must-not-play state (Gone) stops the music and starts the Gone ambience
## (amb_wind_gone, SFX bus, data/audio/music_rules.csv GONE_AMBIENCE + data/audio/sfx.csv).
## Cue placements (title/naming/road/shrine, music_placements.csv) go through music_event();
## M43 drop points drive the tile_gray_sync signal (PLACEHOLDER until the tile system ships).
extends Node

const SFX := "res://data/audio/sfx.csv"

## M43 drop point passed (cue.json drop_points_48k key, e.g. "V8_heavy"): the music leads,
## tiles go gray on these (SL 2026-11-26, L4355). Only for cues with a <cue>_TILE_GRAY_SYNC rule.
signal tile_gray_sync(key: String)

var last_entry_sample := 0        # sample the last hard start began at
var _sync_last := -1               # last playback sample checked for drop points
var last_placement := ""           # music_placements.csv id of the last applied event
var ambience_meta: SfxMeta         # .sfx.json of the current ambience (loop, fades, gain)
var ambience_fade_seconds := 0.0   # last fade started (in or out), for tests
var ambience_target_db := MusicCue.MUTE_DB
var _amb_id := ""
var _amb_tween: Tween

var player: AudioStreamPlayer
var ambience: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var last_sfx := ""          # last play_sfx id (test hook)
var cue: MusicCue
var stream: AudioStreamSynchronized
var state := ""
var mods: Array = []
var location := ""

## Bus levels are data (PLACEHOLDER until the SL/Composer set them). Music sits on its own
## bus so the TOLL attack SFX (SFX bus) can always be mixed above the music bell (M31 Q1).
static func apply_bus_levels() -> void:
	for r in CsvTable.load_file("res://data/audio/bus_levels.csv").rows:
		var i := AudioServer.get_bus_index(StringName(r["bus"]))
		if i >= 0:
			AudioServer.set_bus_volume_db(i, float(r["db"]))

func _ready() -> void:
	apply_bus_levels()
	player = AudioStreamPlayer.new()
	player.bus = &"Music"
	add_child(player)
	ambience = AudioStreamPlayer.new()
	ambience.bus = &"SFX"
	add_child(ambience)
	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = &"SFX"
	add_child(sfx_player)

## Location music (data/audio/location_music.csv) in the state the save gives that map.
func play_location(loc: String, body: Dictionary) -> void:
	for r in CsvTable.load_file("res://data/audio/location_music.csv").rows:
		if r["location"] == loc:
			location = loc
			var c := MusicCue.load_cue(String(r["cue"]))
			play_cue(c.id, c.state_for(body, loc))
			return

func play_cue(cue_id: String, st: String = "Fresh", with_mods: Array = []) -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
		_music_tween = null
		player.volume_db = 0.0
	if cue == null or cue.id != cue_id:
		player.stop()
		cue = MusicCue.load_cue(cue_id)
		stream = cue.build()
		player.stream = stream
		state = ""
	mods = with_mods
	set_state(st)

const TRANSITIONS := "res://data/audio/music_transitions.csv"
var last_transition := ""

## Data-driven cue change (music_transitions.csv). "hard_cut": the old cue stops dead and the
## new one starts at sample 0 in the same call, with no fade on either side (M20 -> M43 on the
## bell strike, SL 2026-11-26). Only hard_cut exists; any other type is an error.
func transition(transition_id: String, st: String = "Fresh") -> void:
	var r := DataTables.row(TRANSITIONS, transition_id)
	assert(cue != null and cue.id == String(r.from), "transition %s from the wrong cue" % transition_id)
	match String(r.type):
		"hard_cut":
			hard_cut(String(r.to), st)
		_:
			push_error("unknown music transition type " + String(r.type))
	last_transition = transition_id

## No separate bell SFX ever fires with a hard cut: the M43 opening strike is in M43 V5 at
## sample 0 (SL 2026-11-26, bible 275f8bb5).
func hard_cut(cue_id: String, st: String = "Fresh", with_mods: Array = [], from_sample: int = 0) -> void:
	player.stop()
	player.volume_db = 0.0
	cue = null
	play_cue(cue_id, st, with_mods)
	player.play(float(from_sample) / float(cue.sample_rate()))
	_sync_last = from_sample - 1
	last_entry_sample = from_sample

## A screen/map/modal event (MusicDirector + music_placements.csv). "start": the cue starts at
## its entry sample even if it is already playing; "keep": nothing changes (no duck, no
## restart). Returns the op applied.
func music_event(event: String) -> String:
	var r := MusicDirector.resolve(event)
	if r.op == "start":
		var c := MusicCue.load_cue(String(r.cue))
		hard_cut(c.id, c.states()[0], [], int(r.entry_sample))
	if r.op != "none":
		last_placement = String(r.id)
	return String(r.op)

## Entering a map: its map and map-kind events (shrine / save point -> M07 bar 1).
func enter_map(map_id: String, flags: Dictionary = {}) -> String:
	# Bible 9c8512f8 Pass 7 §7: no music on Tamar at dusk until M31 at the fight.
	if map_id == "TAMAR_DEV" and int(flags.get("ch1_dusk", 0)) != 0:
		if player != null and player.playing:
			stop()
		last_placement = "TAMAR_DUSK_SILENCE"
		return "silence"
	# Bible 8dd1a6aa Pass 7 §7: no music on the night road until the first shrine
	# box starts M07 (scene_header:ch1_shrine_scene_a). After the trigger is
	# spent, a shrine load / re-entry starts M07 at bar 1.
	if map_id == "night_road":
		if int(flags.get("ch1_shrine_scene_a_done", 0)) == 0:
			if player != null and player.playing:
				stop()
			last_placement = "NIGHT_ROAD_SILENCE"
			return "silence"
		return music_event("scene_header:ch1_shrine_scene_a")
	# L4360 / L4398: once fight 1 is won, M10 owns the caravan road. ROAD_ENTRY (M01 bar 3)
	# must not fire on a re-entry (return from Tamar, suspend resume).
	if map_id == "caravan_road" and int(flags.get("ch1_fight1_done", 0)) != 0:
		var c := MusicCue.load_cue("M10")
		hard_cut("M10", c.states()[0], [], 0)
		last_placement = "ROAD_FIELD_M10"
		return "start"
	var op := "none"
	for e in MusicDirector.map_events(map_id):
		var o := music_event(e)
		if o != "none":
			op = o
	return op

## Current playback position in the cue's samples, or -1 if nothing is playing.
func playback_sample() -> int:
	if cue == null or not player.playing:
		return -1
	return int(player.get_playback_position() * cue.sample_rate())

## Resume a cue at a saved sample (soft-loss M01: L4398). Same as hard_cut at that sample.
func resume_at(cue_id: String, from_sample: int, st: String = "Fresh") -> void:
	hard_cut(cue_id, st, [], from_sample)

## A whisper box is showing. The Gone wind is never ducked by whispers (L4356); there is no
## whisper duck on music in the bible either, so nothing changes.
func whisper_shown() -> void:
	pass

func _process(_delta: float) -> void:
	if cue == null or not player.playing or not cue.syncs_tile_gray():
		return
	var now := int(player.get_playback_position() * cue.sample_rate())
	sync_to(now)

## Emits tile_gray_sync for every drop point between the last checked sample and now.
func sync_to(now_sample: int) -> void:
	for d in cue.drops_between(_sync_last, now_sample):
		tile_gray_sync.emit(String(d.key))
	_sync_last = now_sample

## Battle start: cue + mods from the formation's data, plus flag mods (mist tile).
func play_battle(formation_id: String, flags: Dictionary = {}) -> void:
	var bm := MusicCue.battle_music(formation_id)
	var c := MusicCue.load_cue(String(bm.cue))
	play_cue(c.id, "Default", (bm.mods as Array) + c.mods_for(flags))

## One-shot jingle for an event (jingles.csv), state and mods from flags (M40 PostReveal /
## MistTile). Returns its length in seconds (0 if none), so callers can wait it out.
func play_jingle(event: String, flags: Dictionary = {}) -> float:
	var id := MusicCue.jingle_for(event)
	if id == "":
		return 0.0
	var c := MusicCue.load_cue(id)
	hard_cut(c.id, c.flag_state(flags), c.mods_for(flags))
	return c.length_seconds()

## One-shot SFX (data/audio/sfx.csv). Does not interrupt music or the Gone ambience.
func play_sfx(id: String) -> void:
	var row := DataTables.row(SFX, id)
	if row.is_empty() or String(row.get("file", "")) == "":
		return
	var s = load(String(row.file))
	if s == null:
		return
	sfx_player.stream = s
	sfx_player.play()
	last_sfx = id

## Jingle advance (L4363): the current cue fades out over `secs` and then stops; never a hard
## cut. The caller starts the next cue after the fade.
var fading_out_seconds := -1.0
var _music_tween: Tween
func fade_out(secs: float) -> void:
	fading_out_seconds = secs
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if secs <= 0.0 or not player.playing:
		player.stop()
		return
	_music_tween = create_tween()
	_music_tween.tween_property(player, "volume_db", MusicCue.MUTE_DB, secs)
	_music_tween.tween_callback(player.stop)

## Fresh/Fading/Restored switch layers in place; Gone stops the music and plays the wind.
func set_state(st: String) -> void:
	if cue == null:
		return
	state = st
	cue.apply_state(stream, st, mods)
	if cue.must_not_play(st):
		player.stop()
		_ambience_for(st)
	else:
		_ambience_for("")
		if not player.playing:
			player.play()

func set_state_from_save(body: Dictionary) -> void:
	if cue != null:
		set_state(cue.state_for(body, location))

func _ambience_for(st: String) -> void:
	var amb := ""
	if st != "":
		for r in CsvTable.load_file(MusicCue.RULES).rows:
			if r["id"] == "GONE_AMBIENCE" and r["state"] == st:
				amb = String(r["value"])
	if amb == "":
		_ambience_out()
		return
	if amb == _amb_id and ambience.playing:
		return
	var row := DataTables.row(SFX, amb)
	var s: AudioStream = load(String(row.file))
	var m := SfxMeta.for_audio(String(row.file))
	if m != null and s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = m.loop
		(s as AudioStreamOggVorbis).loop_offset = float(m.loop_start) / float(m.sample_rate)
	elif s is AudioStreamWAV and String(row.loop) == "1":
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = int(round(s.get_length() * (s as AudioStreamWAV).mix_rate))
	ambience_meta = m
	ambience.bus = StringName(row.bus)
	ambience.stream = s
	_amb_id = amb
	ambience_target_db = m.gain_db if m != null else 0.0
	ambience_fade_seconds = m.fade_in if m != null else 0.0
	_kill_amb_tween()
	if ambience_fade_seconds > 0.0:
		ambience.volume_db = MusicCue.MUTE_DB
		ambience.play()
		_amb_tween = create_tween()
		_amb_tween.tween_property(ambience, "volume_db", ambience_target_db, ambience_fade_seconds)
	else:
		ambience.volume_db = ambience_target_db
		ambience.play()

## Gone flag off: fade the ambience out over the .sfx.json fade_out_seconds, then stop.
func _ambience_out() -> void:
	if _amb_id == "":
		return
	_amb_id = ""
	ambience_target_db = MusicCue.MUTE_DB
	ambience_fade_seconds = ambience_meta.fade_out if ambience_meta != null else 0.0
	_kill_amb_tween()
	if ambience_fade_seconds > 0.0 and ambience.playing and is_inside_tree():
		_amb_tween = create_tween()
		_amb_tween.tween_property(ambience, "volume_db", MusicCue.MUTE_DB, ambience_fade_seconds)
		_amb_tween.tween_callback(_ambience_stopped)
	else:
		_ambience_stopped()

func _ambience_stopped() -> void:
	if _amb_id == "":
		ambience.stop()
		ambience.stream = null

func _kill_amb_tween() -> void:
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = null

## Ambience the game wants now ("" once a fade-out has started).
func ambience_id() -> String:
	return _amb_id

func stop() -> void:
	player.stop()
	_ambience_for("")
	cue = null
	state = ""

## Kept for older callers (M0 stub API).
func set_layer(_cue: StringName, _layer: int, _on: bool) -> void:
	pass
