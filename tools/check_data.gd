## CI: schema validation for every data/ table + unknown-file check.
extends SceneTree

func _initialize() -> void:
	var errs: PackedStringArray = []
	for p in Schemas.TABLES:
		var t := CsvTable.load_file(p)
		errs.append_array(DataValidator.validate_table(t, Schemas.TABLES[p]))
	for f in _csvs("res://data"):
		if not Schemas.TABLES.has(f):
			errs.append("%s: no schema registered in src/data/schemas.gd" % f)
	# Sprite palettes per on-screen roster (Pass 11 cap of 8 incl. Edric; SL L4364).
	# Flag-gated NPCs (Orrin at dusk) are counted only in the states where they appear.
	for r in CsvTable.load_file("res://data/maps/field_maps.csv").rows:
		var m := FieldMap.load_map(String(r["id"]))
		for flags in m.palette_flag_sets():
			var e := m.palette_cap_error_for(flags)
			if e != "":
				errs.append(e)
	# Battle message box vs party sprites / pops, and formation y >= ENEMY_Y_MIN (G-04).
	errs.append_array(BattleView.layout_errors())
	for e in errs:
		printerr("DATA ERROR ", e)
	print("DATA tables=%d errors=%d" % [Schemas.TABLES.size(), errs.size()])
	quit(1 if errs.size() > 0 else 0)

func _csvs(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".csv"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_csvs(dir.path_join(d)))
	return out
