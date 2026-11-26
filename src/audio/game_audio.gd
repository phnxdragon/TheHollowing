## Autoload: music + ambience (Pass 10 §1b, §4; Pass 11 §1). One AudioStreamPlayer (Music
## bus) plays a MusicCue's AudioStreamSynchronized; Mist-state layer switching only changes
## stem volumes. A must-not-play state (Gone) stops the music and starts the Gone ambience
## (amb_wind_gone, SFX bus, data/audio/music_rules.csv GONE_AMBIENCE + data/audio/sfx.csv).
extends Node

const SFX := "res://data/audio/sfx.csv"

var player: AudioStreamPlayer
var ambience: AudioStreamPlayer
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

## Location music (data/audio/location_music.csv) in the state the save gives that map.
func play_location(loc: String, body: Dictionary) -> void:
	for r in CsvTable.load_file("res://data/audio/location_music.csv").rows:
		if r["location"] == loc:
			location = loc
			var c := MusicCue.load_cue(String(r["cue"]))
			play_cue(c.id, c.state_for(body, loc))
			return

func play_cue(cue_id: String, st: String = "Fresh", with_mods: Array = []) -> void:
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
func hard_cut(cue_id: String, st: String = "Fresh", with_mods: Array = []) -> void:
	player.stop()
	player.volume_db = 0.0
	cue = null
	play_cue(cue_id, st, with_mods)
	player.play(0.0)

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
		ambience.stop()
		ambience.stream = null
		return
	var row := DataTables.row(SFX, amb)
	var s: AudioStream = load(String(row.file))
	if s is AudioStreamWAV and String(row.loop) == "1":
		(s as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(s as AudioStreamWAV).loop_end = int(round(s.get_length() * (s as AudioStreamWAV).mix_rate))
	ambience.bus = StringName(row.bus)
	if ambience.stream != s:
		ambience.stream = s
	if not ambience.playing:
		ambience.play()

func ambience_id() -> String:
	if ambience.stream == null:
		return ""
	for r in CsvTable.load_file(SFX).rows:
		if r["file"] == ambience.stream.resource_path:
			return String(r["id"])
	return ""

func stop() -> void:
	player.stop()
	_ambience_for("")
	cue = null
	state = ""

## Kept for older callers (M0 stub API).
func set_layer(_cue: StringName, _layer: int, _on: bool) -> void:
	pass
