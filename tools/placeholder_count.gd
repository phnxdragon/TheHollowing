## CI: prints placeholder count. `-- --require-zero` fails (M1 exit builds).
extends SceneTree

func _initialize() -> void:
	var total := 0
	for p in Schemas.TABLES:
		var t := CsvTable.load_file(p)
		var n := DataValidator.count_placeholders(t, Schemas.TABLES[p])
		if n > 0:
			print("PLACEHOLDER %s %d" % [p, n])
		total += n
	print("PLACEHOLDERS total=%d" % total)
	if "--require-zero" in OS.get_cmdline_user_args() and total > 0:
		printerr("PLACEHOLDERS must be 0 for this build")
		quit(1)
		return
	quit(0)
