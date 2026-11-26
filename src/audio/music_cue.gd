## One region cue as synchronized stems (Pass 10 §1b, §4; M1-22/M1-23).
## Reads the Composer's <cue>.cue.json: stems, alternates (e.g. V1_lead_fading) and the
## Mist states (Fresh / Fading / Gone / Restored -> which stems sound). All stems and
## alternates go into ONE AudioStreamSynchronized so they share a single clock; a state
## change only changes volumes, never restarts or seeks a stem, so they stay sample-aligned.
## The game flag that drives a cue's state is DATA (data/audio/music_state_flags.csv);
## cue.json's flag names are PLACEHOLDER.
class_name MusicCue
extends RefCounted

const MUTE_DB := -80.0
const STATES: PackedStringArray = ["Fresh", "Fading", "Gone", "Restored"]   # SaveState town_text 0..3
const FLAGS := "res://data/audio/music_state_flags.csv"
const RULES := "res://data/audio/music_rules.csv"
const MODS := "res://data/audio/music_mods.csv"

var id: String
var dir: String
var cue: Dictionary
var files: PackedStringArray = []   # stems then alternates; index = sync stream index
var keys: PackedStringArray = []    # "V1_lead", "V1_lead_fading", ...

static func load_cue(cue_id: String) -> MusicCue:
	var c := MusicCue.new()
	c.id = cue_id
	c.dir = "res://assets/audio/music/%s/" % cue_id
	c.cue = JSON.parse_string(FileAccess.get_file_as_string(c.dir + cue_id + ".cue.json"))
	for s in c.cue.stems:
		c.files.append(String(s.file))
	for a in c.cue.get("alternates", []):
		c.files.append(String(a.file))
	for f in c.files:
		c.keys.append(f.trim_prefix(cue_id + "_").trim_suffix(".ogg"))
	return c

func loop_samples() -> int:
	return int(cue.loop.length_samples) if cue.get("loop") != null else int(cue.length_samples)

## Jingles (M40/M41): cue.json loop null + one_shot true; stems import loop=false.
func is_one_shot() -> bool:
	return cue.get("loop") == null and bool(cue.get("one_shot", false))

func length_seconds() -> float:
	return float(loop_samples()) / float(sample_rate())

## A whole-cue state picked by a game flag (music_state_flags.csv rows "state:<State>"), e.g.
## M40 PostReveal (*_cut stems; flag name PLACEHOLDER, unused in M1). Else "Default".
func flag_state(body: Dictionary) -> String:
	for r in CsvTable.load_file(FLAGS).rows:
		if r["cue"] == id and String(r["location"]).begins_with("state:"):
			var parts := String(r["flag"]).split(":")
			if int((body.get(parts[0], {}) as Dictionary).get(parts[1], 0)) != 0:
				return String(r["location"]).trim_prefix("state:")
	return "Default"

## Voice drop points from cue.json "drop_points_48k" (M43 The Summoning: tiles gray on these,
## SL 2026-11-26 `tile_gray_sync`, PLACEHOLDER). Returns [{key, sample}] sorted by sample, in the
## cue's own sample rate; entries without "sample_48k" are skipped. Wired by GameAudio
## (signal tile_gray_sync) when music_rules.csv has a "<cue>_TILE_GRAY_SYNC" row (PLACEHOLDER).
func drop_offsets() -> Array:
	var out := []
	var pts: Dictionary = cue.get("drop_points_48k", {})
	var sr := sample_rate()
	for k in pts:
		var p = pts[k]
		if p is Dictionary and p.has("sample_48k"):
			out.append({"key": String(k), "sample": int(int(p.sample_48k) * sr / 48000)})
	out.sort_custom(func(a, b): return a.sample < b.sample or (a.sample == b.sample and a.key < b.key))
	return out

## Drop points crossed while playback moved from sample a (exclusive) to b (inclusive); a drop
## at sample 0 fires on the first tick (a = -1).
func drops_between(a: int, b: int) -> Array:
	return drop_offsets().filter(func(d): return d.sample > a and d.sample <= b)

## The cue's music leads a tile-gray sync (music_rules.csv <cue>_TILE_GRAY_SYNC, value
## drop_points_48k). PLACEHOLDER until the tile system ships (SL 2026-11-26, L4355).
func syncs_tile_gray() -> bool:
	for r in CsvTable.load_file(RULES).rows:
		if r["id"] == id + "_TILE_GRAY_SYNC" and r["value"] == "drop_points_48k":
			return true
	return false

## Gone gets no breath stems (music_rules.csv GONE_NO_BREATH, L4356).
static func no_breath(state: String) -> bool:
	for r in CsvTable.load_file(RULES).rows:
		if r["id"] == "GONE_NO_BREATH" and r["state"] == state and r["value"] == "no_breath":
			return true
	return false

## Jingle cue for a game event (data/audio/jingles.csv: BATTLE_WIN -> M40, GAME_OVER -> M41).
static func jingle_for(event: String) -> String:
	return String(DataTables.row("res://data/audio/jingles.csv", event).get("cue", ""))

func sample_rate() -> int:
	return int(cue.format.sample_rate)

func build() -> AudioStreamSynchronized:
	var s := AudioStreamSynchronized.new()
	s.stream_count = files.size()
	for i in files.size():
		s.set_sync_stream(i, load(dir + files[i]))
	return s

## data/audio/music_rules.csv value for (this cue or "any", state), or "".
func rule(state: String) -> String:
	for r in CsvTable.load_file(RULES).rows:
		if (r["cue"] == id or r["cue"] == "any") and r["state"] == state and r["value"] != "" and r["id"].begins_with(id + "_"):
			return String(r["value"])
	return ""

## Stems on in a state. A state may borrow another's stems via data (M16 Restored -> Fresh
## until the post-M1 V2_harmony_restored stem arrives). Keys not delivered are never "on".
## Battle cues (M30/M31) have one "Default" state plus data mods (music_mods.csv):
## "mist_tile" mutes V2_harmony, "bell_boss" swaps V5_bell -> V5_bell_B (Warden).
func stems_on(state: String, mods: Array = []) -> Array:
	assert(state in states() or (cue.states.has("Default") and state in STATES))
	if must_not_play(state):
		return []
	var r := rule(state)
	var src := r if r in states() else state
	if not cue.states.has(src) and cue.states.has("Default"):
		src = "Default"   # dungeon/battle cues: Fresh (and Fading until its stems exist) play Default
	var on: Array = (cue.states.get(src, []) as Array).filter(func(k): return k in keys)
	if no_breath(state):
		on = on.filter(func(k): return not String(k).contains("breath"))
	for m in CsvTable.load_file(MODS).rows:
		if m["cue"] != id or not (m["mod"] in mods):
			continue
		var i := on.find(m["stem"])
		if i < 0:
			continue
		if m["op"] == "mute":
			on.remove_at(i)
		elif m["op"] == "swap":
			on[i] = m["with"]
	return on

## States this cue defines: region/town cues use STATES; battle cues use "Default".
func states() -> PackedStringArray:
	var out := PackedStringArray()
	for k in cue.states:
		if not String(k).ends_with("_PROPOSAL"):
			out.append(String(k))
	for k in STATES:
		if not (k in out) and rule(k) != "":
			out.append(k)
	return out

## Mods switched on by game flags (music_state_flags.csv rows with location "mod:<name>").
func mods_for(body: Dictionary) -> Array:
	var out := []
	for r in CsvTable.load_file(FLAGS).rows:
		if r["cue"] == id and String(r["location"]).begins_with("mod:"):
			var parts := String(r["flag"]).split(":")
			if int((body.get(parts[0], {}) as Dictionary).get(parts[1], 0)) != 0:
				out.append(String(r["location"]).trim_prefix("mod:"))
	return out

## cue.json "must_not_play_when" (flag name PLACEHOLDER) is mapped through data:
## music_rules.csv <cue>_MUST_NOT_PLAY_<STATE> = must_not_play. Gone also has no stems.
func must_not_play(state: String) -> bool:
	if rule(state) == "must_not_play":
		return true
	return cue.states.has(state) and (cue.states[state] as Array).is_empty()

## dB per sync stream for a state. Gone = all muted (the player also stops; Pass 10 §4).
func volumes_for(state: String, mods: Array = []) -> PackedFloat32Array:
	var on: Array = stems_on(state, mods)
	var out := PackedFloat32Array()
	for k in keys:
		out.append(0.0 if k in on else MUTE_DB)
	return out

func apply_state(stream: AudioStreamSynchronized, state: String, mods: Array = []) -> void:
	var v := volumes_for(state, mods)
	for i in v.size():
		stream.set_sync_stream_volume(i, v[i])

func is_silent(state: String) -> bool:
	return stems_on(state).is_empty()

## Which state the save says this cue is in, through the data-mapped flag. A per-location
## row (towns: one shared cue, a flag set per map) wins over the cue-wide "any" row.
## "town_text:TAMAR" -> body.town_text["TAMAR"] (0 Fresh / 1 Fading / 2 Gone / 3 Restored).
func state_for(body: Dictionary, location: String = "") -> String:
	var pick := {}
	for r in CsvTable.load_file(FLAGS).rows:
		if r["cue"] != id or String(r["location"]).contains(":"):
			continue
		if r["location"] == location and location != "":
			pick = r
			break
		if r["location"] == "any" and pick.is_empty() and not String(r["flag"]).is_empty():
			pick = r
	if pick.is_empty():
		return "Fresh"
	var parts := String(pick["flag"]).split(":")
	if parts[0] == "const":   # fixed state for this map (e.g. Ch 1 cistern is Fresh only)
		return STATES[clampi(int(parts[1]), 0, STATES.size() - 1)]
	var v := int((body.get(parts[0], {}) as Dictionary).get(parts[1], 0))
	return STATES[clampi(v, 0, STATES.size() - 1)]

## Battle music for a formation (data/audio/battle_music.csv): explicit row, else
## any_boss / any_regular by the members' boss flag. Returns {cue, mods}.
static func battle_music(formation_id: String) -> Dictionary:
	var t := CsvTable.load_file("res://data/audio/battle_music.csv")
	for r in t.rows:
		if r["formation"] == formation_id:
			return {"cue": String(r["cue"]), "mods": [] if r["mods"] == "none" else Array(String(r["mods"]).split(" "))}
	var boss := false
	for m in String(DataTables.row("res://data/stats/formations.csv", formation_id).members).split(" "):
		boss = boss or String(DataTables.row("res://data/stats/enemies.csv", m).boss) == "1"
	for r in t.rows:
		if r["formation"] == ("any_boss" if boss else "any_regular"):
			return {"cue": String(r["cue"]), "mods": []}
	return {}
