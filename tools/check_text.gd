## CI: 28x3 validator over every text table (minimal; see src/ui/text_fit.gd).
extends SceneTree

func _initialize() -> void:
	var errs := 0
	var n := 0
	for p in Schemas.TABLES:
		var s: Dictionary = Schemas.TABLES[p]
		if not s.get("text", false):
			continue
		var t := CsvTable.load_file(p)
		for r in t.rows:
			n += 1
			for e in TextFit.check(r["text"], r.get("speaker", "")):
				printerr("TEXT ERROR %s:%d [%s] %s" % [p, r["_line"], r[s["key"]], e])
				errs += 1
	print("TEXT strings=%d errors=%d (28x3 minimal validator)" % [n, errs])
	quit(1 if errs > 0 else 0)
