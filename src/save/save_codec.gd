## Save file format (Pass 11 §5): versioned JSON with a checksum. Pure.
## File = {"format":"HOLLOWING_SAVE","checksum":"sha256:<hex>","body":"<json text>"}
## The body is kept as an exact string so the checksum is byte-stable across parsers.
## body = {"header": {...}, "data": {...}}
## header = format_version, utc_timestamp (ISO-8601 Z), playtime_frames, save_counter
## (monotonic; new M1 shrine slots use a global counter), device_id, kind (manual|suspend|checkpoint), location (map id,
## shown in the conflict picker), plus checkpoint_id for checkpoints.
## JSON numbers come back as floats; decode turns integral floats back into ints
## (all game state is integer, Pass 11 §7).
class_name SaveCodec
extends RefCounted

const MAGIC := "HOLLOWING_SAVE"
const FORMAT_VERSION := 2

static func make_header(kind: String, data: Dictionary, save_counter: int, device_id: String, unix_time: int = -1) -> Dictionary:
	if unix_time < 0:
		unix_time = int(Time.get_unix_time_from_system())
	return {
		"format_version": FORMAT_VERSION,
		"utc_timestamp": Time.get_datetime_string_from_unix_time(unix_time, false) + "Z",
		"playtime_frames": int(data.get("playtime_frames", 0)),
		"save_counter": save_counter,
		"device_id": device_id,
		"kind": kind,
		"location": String(data.get("map", "")),
	}

static func encode(header: Dictionary, data: Dictionary) -> String:
	var body := JSON.stringify({"header": header, "data": data}, "", true)
	return JSON.stringify({"format": MAGIC, "checksum": "sha256:" + body.sha256_text(), "body": body}, "  ", true) + "\n"

## Returns {"ok": bool, "error": String, "header": Dictionary, "data": Dictionary}
static func decode(text: String) -> Dictionary:
	var r := {"ok": false, "error": "", "header": {}, "data": {}}
	var outer = JSON.parse_string(text)
	if not (outer is Dictionary) or outer.get("format", "") != MAGIC:
		r.error = "not a save file"
		return r
	var body: String = outer.get("body", "")
	if outer.get("checksum", "") != "sha256:" + body.sha256_text():
		r.error = "checksum mismatch"
		return r
	var inner = JSON.parse_string(body)
	if not (inner is Dictionary) or not inner.has("header") or not inner.has("data"):
		r.error = "bad body"
		return r
	r.header = to_ints(inner.header)
	r.data = to_ints(inner.data)
	r.ok = true
	return r

static func to_ints(v):
	if v is float and is_equal_approx(v, roundf(v)) and absf(v) < 9.0e15:
		return int(v)
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(to_ints(x))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = to_ints(v[k])
		return d
	return v
