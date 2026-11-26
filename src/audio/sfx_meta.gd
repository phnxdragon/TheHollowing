## Reads an SFX/ambience .sfx.json beside its audio (amb_wind_gone, L4356): loop points, fades
## and playback gain come from the file, never from code. The fade and level values are
## PLACEHOLDER in the json until the Composer/SL set them.
class_name SfxMeta
extends RefCounted

var asset := ""
var loop := false
var loop_start := 0        # samples
var loop_end := 0          # samples
var sample_rate := 48000
var fade_in := 0.0         # seconds
var fade_out := 0.0        # seconds
var gain_db := 0.0
var bus := ""

## Meta for an audio file: "<file without extension>.sfx.json". null if there is none.
static func for_audio(audio_path: String) -> SfxMeta:
	var p := audio_path.get_basename() + ".sfx.json"
	if not FileAccess.file_exists(p):
		return null
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	var m := SfxMeta.new()
	m.asset = String(d.asset)
	m.loop = bool(d.loop.loop)
	m.loop_start = int(d.loop.start_sample)
	m.loop_end = int(d.loop.end_sample)
	m.sample_rate = int(d.format.sample_rate)
	m.fade_in = float(d.fade.fade_in_seconds)
	m.fade_out = float(d.fade.fade_out_seconds)
	m.gain_db = float(d.level.playback_gain_db)
	m.bus = String(d.get("bus", ""))
	return m
