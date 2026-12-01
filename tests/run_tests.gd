## Plain GDScript test runner (no addons). Runs every tests/unit/test_*.gd;
## each test is a method named test_* returning nothing; use check()/eq().
extends SceneTree

const SUITE_SAVES := "user://test_tmp/unit_suite"

func _isolate_saves() -> void:
	var gs := root.get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend(SUITE_SAVES)

func _initialize() -> void:
	await process_frame   # root is in the tree from here on (audio players need it)
	_isolate_saves()
	var failed := 0
	var passed := 0
	for f in DirAccess.get_files_at("res://tests/unit"):
		if not (f.begins_with("test_") and f.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/unit/" + f)
		if script == null or not script.can_instantiate():
			failed += 1
			printerr("FAIL %s does not compile" % f)
			continue
		var suite = script.new()
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			suite.failures = []
			_isolate_saves()
			suite.call(name)
			_isolate_saves()
			if suite.failures.is_empty():
				passed += 1
			else:
				failed += 1
				for msg in suite.failures:
					printerr("FAIL %s::%s %s" % [f, name, msg])
	print("TESTS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
