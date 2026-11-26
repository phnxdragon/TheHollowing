## First playable (M1-11 field + one NPC talk + placeholder M1-17 Warden battle). Owns the field,
## the text runner and the battle inside the 256x224 world; switches the TouchLayer mode and
## GameInput.context; plays only cleared music (M16 in Tamar, M31 for the Warden, M40 on a win,
## M41 on a loss; jingles.csv). After the result jingle has played out it returns to the field.
## Flow: FIELD -> (NPC talk: TEXT) -> FIELD -> (trigger: BATTLE) -> win or lose -> FIELD.
class_name PlaySession
extends Node

signal state_changed(state: StringName)
signal talk_finished(npc_id: String)
signal battle_finished(result: int)

const MAP_ID := "TAMAR_DEV"

var world: Node                 # the 256x224 SubViewport (GameDisplay.world)
var touch: Node                 # TouchLayer or null
var state: StringName = &"field"
var field_model: FieldModel
var field_view: FieldView
var text: TextRunner
var battle_view: BattleView
var battle_model: BattleModel
var rng := Pcg32.new()
var last_result := -1
var audio_on := true

func start(world_node: Node, touch_layer: Node = null, seed_value: int = 0) -> void:
	world = world_node
	touch = touch_layer
	var gr := get_node_or_null("/root/GameRng")
	rng.seed_with(seed_value if seed_value != 0 else (gr.seed_value if gr else 1), 0x46_50)  # stream "FP"
	field_model = FieldModel.new(FieldMap.load_map(MAP_ID))
	field_view = FieldView.new()
	field_view.name = "Field"
	world.add_child(field_view)
	field_view.setup(field_model)
	text = TextRunner.new()
	text.name = "Text"
	world.add_child(text)
	text.finished.connect(_on_text_done)
	_enter_field()

func _gi() -> Node:
	return get_node_or_null("/root/GameInput")

func _set_state(s: StringName) -> void:
	state = s
	var gi := _gi()
	if gi:
		gi.context = "field_idle" if s == &"field" else ""
	if touch:
		touch.set_mode({&"field": TouchLayer.Mode.FIELD, &"text": TouchLayer.Mode.TEXT, &"battle": TouchLayer.Mode.MENU}[s])
	state_changed.emit(s)

func _music_location() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_location(field_model.map.location, {})

func _enter_field() -> void:
	_confirm_latch = true
	field_view.visible = true
	_set_state(&"field")
	_music_location()

func _physics_process(_d: float) -> void:
	if state == &"battle":
		_process_result()
		return
	if state != &"field" or text.is_modal():
		return
	var gi := _gi()
	if gi == null:
		return
	var act := {"up": gi.held(&"up"), "down": gi.held(&"down"), "left": gi.held(&"left"),
		"right": gi.held(&"right"), "confirm": gi.pressed(&"confirm") and not _confirm_latch}
	if _confirm_latch and not gi.held(&"confirm"):
		_confirm_latch = false
	for e in field_model.tick(act):
		match e.type:
			"talk":
				_talk(e.npc)
				return
			"trigger":
				if e.trigger.kind == "battle":
					_battle(String(e.trigger.formation))
					return

var _talk_npc := ""
## The CONFIRM that closes a box or ends a battle must not also act on the field (it would
## re-open the talk). Field CONFIRM waits until the button is released once.
var _confirm_latch := false

func _talk(npc: Dictionary) -> void:
	_talk_npc = String(npc.id)
	var rows := []
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		if String(r["beat"]) == String(npc.beat):
			rows.append(r)
	_set_state(&"text")
	var hero := "EDRIC"
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		hero = gs.hero_name()
	text.play(rows, hero)

func _on_text_done(_choices: Dictionary) -> void:
	_enter_field()
	talk_finished.emit(_talk_npc)

func _battle(formation: String) -> void:
	battle_model = BattleModel.new(formation, rng)
	battle_view = BattleView.new()
	battle_view.name = "Battle"
	battle_view.touch = touch
	field_view.visible = false
	world.add_child(battle_view)
	_set_state(&"battle")
	battle_view.setup(battle_model)
	battle_view.finished.connect(_on_battle_done)
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_battle(formation)

## Win or lose both return to the field for the first playable. The real lose path is
## WAKE AT CHECKPOINT (Pass 11 §5, A-01 top-up) and is not wired here (listed).
var _result_wait := -1     # physics frames left of the result jingle (battle screen held)
var jingle_cue := ""
var jingle_played := ""   # what GameAudio actually started (test hook)

func _on_battle_done(result: int) -> void:
	last_result = result
	var ev := "BATTLE_WIN" if result == BattleModel.Result.WIN else "GAME_OVER"
	jingle_cue = MusicCue.jingle_for(ev)
	var secs := MusicCue.load_cue(jingle_cue).length_seconds() if jingle_cue != "" else 0.0
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_jingle(ev, {})
		jingle_played = ga.cue.id if ga.cue else ""
	# Return when the jingle ends (PLACEHOLDER pacing: no skip rule in the bible yet).
	_result_wait = int(ceil(secs * Engine.physics_ticks_per_second))
	if _result_wait <= 0:
		_return_from_battle()

func _process_result() -> void:
	if _result_wait > 0:
		_result_wait -= 1
		if _result_wait == 0:
			_result_wait = -1
			_return_from_battle()

func _return_from_battle() -> void:
	var result := last_result
	battle_view.queue_free()
	battle_view = null
	_enter_field()
	battle_finished.emit(result)
