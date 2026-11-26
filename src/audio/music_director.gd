## Where cues start and what leaves them alone (M1-22 batch 2). Pure logic over data, so it is
## unit-tested without the screens that will call it (title, naming, road, shrine are not built):
##  - data/audio/music_placements.csv: event -> {cue, entry, op} ("-" = none for keep rows). op "start" = hard start of the
##    cue at the entry (bar 1 = 0, or a named cue.json entry_points_48k such as M01 caravan_road
##    260875), even when that cue is already playing (New Game / map entry restart it).
##    op "keep" = the music is left exactly as it is: no duck, no restart (save UI, gray flash).
##  - data/maps/map_kinds.csv: a map's kind (shrine / save_point) adds a "map_kind:<kind>" event.
##  - data/audio/battle_return_music.csv: the cue after a formation's victory jingle (Fight 1 ->
##    M10), else the location's own music.
class_name MusicDirector
extends RefCounted

const PLACEMENTS := "res://data/audio/music_placements.csv"
const RETURNS := "res://data/audio/battle_return_music.csv"
const KINDS := "res://data/maps/map_kinds.csv"

## Events for entering a map: "map:<id>" and, if the map has a kind, "map_kind:<kind>".
static func map_events(map_id: String) -> Array:
	var out := ["map:" + map_id]
	var k: Dictionary = DataTables.table(KINDS).get(map_id, {})
	if not k.is_empty():
		out.append("map_kind:" + String(k.kind))
	return out

## {op: "start"|"keep"|"none", cue, entry_sample, id}. "none" = no placement for this event.
static func resolve(event: String) -> Dictionary:
	for r in CsvTable.load_file(PLACEMENTS).rows:
		if String(r["event"]) != event:
			continue
		if String(r["op"]) == "keep":
			return {"op": "keep", "cue": "", "entry_sample": -1, "id": String(r["id"])}
		var cue_id := String(r["cue"])
		return {"op": "start", "cue": cue_id, "entry_sample": entry_sample(cue_id, String(r["entry"])), "id": String(r["id"])}
	return {"op": "none", "cue": "", "entry_sample": -1, "id": ""}

## Entry "0" / an int = that sample; a name = cue.json entry_points_48k[name].sample (at 48 kHz,
## scaled to the cue's rate). Unknown names are an error (no guessing).
static func entry_sample(cue_id: String, entry: String) -> int:
	if entry.is_valid_int():
		return int(entry)
	var c := MusicCue.load_cue(cue_id)
	var pts: Dictionary = c.cue.get("entry_points_48k", {})
	assert(pts.has(entry), "%s has no entry point %s" % [cue_id, entry])
	if not pts.has(entry):
		push_error("%s has no entry point %s" % [cue_id, entry])
		return 0
	return int(int(pts[entry].sample) * c.sample_rate() / 48000)

## Field cue after a won battle: the formation's return cue if data names one, else location_cue.
static func after_battle(formation: String, location_cue: String) -> String:
	var r: Dictionary = DataTables.table(RETURNS).get(formation, {})
	return String(r.cue) if not r.is_empty() else location_cue
