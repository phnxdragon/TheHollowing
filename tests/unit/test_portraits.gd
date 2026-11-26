extends TestCase
## M1-06 party portraits, SL QA PASS 11:14 PT (bible md5 0ab19391). Field boxes only.

const SHEETS := {
	"EDRIC": "res://assets/art/portraits/edric.png",
	"TOBIN": "res://assets/art/portraits/tobin.png",
	"NELL": "res://assets/art/portraits/nell.png",
	"ORRIN": "res://assets/art/portraits/orrin.png",
	"SEFA": "res://assets/art/portraits/sefa.png",
	"OTTILIE": "res://assets/art/portraits/ottilie.png",
}

func test_six_final_portraits_are_imported_at_40x48() -> void:
	for id in SHEETS:
		var path: String = SHEETS[id]
		check(FileAccess.file_exists(path), path)
		var img := Image.new()
		eq(img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)), OK, path)
		eq(img.get_width(), 40, path)
		eq(img.get_height(), 48, path)
	eq(TextBoxView.new().portrait_path("EDRIC"), "res://assets/art/portraits/edric.png")
	eq(TextBoxView.new().portrait_path("OTTILIE"), "res://assets/art/portraits/ottilie.png")

func test_textbox_loads_party_portraits_and_falls_back_when_missing() -> void:
	var v := TextBoxView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	for id in SHEETS:
		var tex := v.portrait_texture(id)
		check(tex != null, id)
		eq(tex.get_width(), 40, id)
		eq(tex.get_height(), 48, id)
	check(v.portrait_texture("FATHER") == null, "undelivered speakers stay on the gray box")
	check(v.portrait_texture("HESPER") == null)
	v.free()

func test_battle_boxes_do_not_carry_portraits() -> void:
	eq(BattleText.portrait_errors(), PackedStringArray())
	# Mid-fight and result boxes are speech + SYSTEM, never a portrait window.
	for r in CsvTable.load_file("res://data/battle/battle_messages.csv").rows:
		check(not BattleText.row_carries_portrait(r), String(r.get("id", "")))
