extends TestCase
## Pass 7 §7 Ch 1 §1 / bible 455fb3cc: CH1_NAMING_01 ("Name the sellsword." /
## "(5 letters)") shows before the naming grid. The string id already lives in
## strings_en.csv.

const PROMPT_KEY := "CH1_NAMING_01"
const PROMPT_TEXT := "Name the sellsword.\n(5 letters)"

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "")
	return [world, s]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		s._unbind_naming_touch()
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func drain_naming_prompt(s: PlaySession) -> void:
	var guard := 0
	while s.state == &"text" and s._naming_prompt and guard < 400:
		if s.text != null and s.text.model != null:
			s.text.model.tick({"confirm": true})
			if not s.text.model.active():
				s._on_text_done(s.text.model.choices)
		guard += 1

func test_csv_keeps_the_bible_prompt() -> void:
	var row := DataTables.row("res://data/text/strings_en.csv", PROMPT_KEY)
	eq(row.beat, "ch1_naming_1")
	eq(row.text, "Name the sellsword.\\n(5 letters)", "bible Pass 7 §7 Ch 1 §1 / 455fb3cc")
	eq(String(row.text).replace("\\n", "\n"), PROMPT_TEXT)

func test_new_game_shows_ch1_naming_01_before_the_grid() -> void:
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	eq(s.state, &"text", "prompt box is up before the grid")
	check(s._naming_prompt, "naming prompt is the first new-game box")
	check(s.text != null and s.text.is_modal(), "CH1_NAMING_01 is modal")
	eq(s.text.model.current().get("key", ""), PROMPT_KEY)
	eq(s.text.model.full_text(), PROMPT_TEXT)
	check(s.naming_view != null, "grid is built but inert until the box closes")
	eq(s.naming_model.done, false)
	# A confirm that closes the prompt must not also fire END (cursor starts there).
	drain_naming_prompt(s)
	eq(s.state, &"naming")
	eq(s.naming_model.done, false, "prompt confirm does not fire END")
	eq(s.naming_model.name, "EDRIC")
	_free(world, s)
