## CI: art import validation over assets/**/*.png (stub level, see lib/png_check.gd).
extends SceneTree

const PngCheck = preload("res://tools/lib/png_check.gd")
const SIZES := "res://data/art/sprite_sizes.csv"
## Which frame size (data/art/sprite_sizes.csv) a sprite sheet is cut into; longest prefix wins.
## Sheets must be whole multiples of the frame (Pass 11 §3 locked: field 16x24, party 24x32, Warden 64x64).
const FRAME_DIRS := {
	"res://assets/sprites/field/": "FIELD_CHARACTER",
	"res://assets/sprites/battle/": "BATTLE_PARTY",
	"res://assets/sprites/battle/bell_warden": "BELL_WARDEN",
}

static func frame_id_for(path: String) -> String:
	var best := ""
	for p in FRAME_DIRS:
		if path.begins_with(p) and p.length() > best.length():
			best = p
	return FRAME_DIRS.get(best, "")

static func frame_errors(path: String, w: int, h: int) -> PackedStringArray:
	var id := frame_id_for(path)
	if id == "":
		return PackedStringArray()
	var fw := DataTables.int_of(SIZES, id, "w")
	var fh := DataTables.int_of(SIZES, id, "h")
	if w <= 0 or h <= 0 or w % fw != 0 or h % fh != 0:
		return PackedStringArray(["%s: %dx%d is not a whole number of %s frames (%dx%d)" % [path, w, h, id, fw, fh]])
	return PackedStringArray()

func _initialize() -> void:
	var files := _pngs("res://assets")
	var errs := 0
	for f in files:
		var b := FileAccess.get_file_as_bytes(f)
		var errs_f := PngCheck.check(f)
		if b.size() >= 24:
			errs_f.append_array(frame_errors(f, _be32(b, 16), _be32(b, 20)))
		for e in errs_f:
			printerr("ART ERROR ", e)
			errs += 1
	print("ART pngs=%d errors=%d (indexed + <=16-colour palette + sprite frame sizes; stub)" % [files.size(), errs])
	quit(1 if errs > 0 else 0)

static func _be32(b: PackedByteArray, o: int) -> int:
	return (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]

func _pngs(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.to_lower().ends_with(".png"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_pngs(dir.path_join(d)))
	return out
