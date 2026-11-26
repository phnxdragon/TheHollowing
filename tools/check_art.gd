## CI: art import validation over assets/**/*.png (stub level, see lib/png_check.gd).
extends SceneTree

const PngCheck = preload("res://tools/lib/png_check.gd")

func _initialize() -> void:
	var files := _pngs("res://assets")
	var errs := 0
	for f in files:
		for e in PngCheck.check(f):
			printerr("ART ERROR ", e)
			errs += 1
	print("ART pngs=%d errors=%d (indexed + <=16-colour palette; stub)" % [files.size(), errs])
	quit(1 if errs > 0 else 0)

func _pngs(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.to_lower().ends_with(".png"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_pngs(dir.path_join(d)))
	return out
