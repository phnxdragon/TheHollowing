## First playable (M1-11 field + one NPC talk + placeholder M1-17 Warden battle). Owns the field,
## the text runner and the battle inside the 256x224 world; switches the TouchLayer mode and
## GameInput.context; plays only cleared music (M16 in Tamar, M31 for the Warden, M40 on a win,
## M41 on a loss; jingles.csv). Result pacing is data (battle_rules.csv, SL L4362 (3)(4) as
## amended by L4363): victory shows VICTORY then XP/GELD and takes input after
## VICTORY_INPUT_AFTER_MS; game over shows WAKE AT CHECKPOINT / LOAD SAVE and takes CONFIRM or
## a tap anywhere after GAME_OVER_INPUT_AFTER_MS while M41 plays; on advance the jingle fades
## out over JINGLE_FADE_OUT_MS (PLACEHOLDER), then the next screen and cue start.
## Neither game-over option is wired in the first playable: both return to the field (M1 bug,
## docs/conflicts.md). After Fight 1 the return cue is data (battle_return_music.csv).
## Flow: FIELD -> (NPC talk: TEXT) -> FIELD -> (trigger: BATTLE) -> result -> FIELD.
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
		if last_result == BattleModel.Result.WIN and battle_model != null and ga.cue != null:
			var want := MusicDirector.after_battle(battle_model.formation, ga.cue.id)
			if want != ga.cue.id:
				var c := MusicCue.load_cue(want)
				ga.play_cue(want, c.state_for({}, field_model.map.location))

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
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		battle_view.hero = gs.hero_name()
	field_view.visible = false
	world.add_child(battle_view)
	_set_state(&"battle")
	battle_view.setup(battle_model)
	battle_view.finished.connect(_on_battle_done)
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_battle(formation)

var jingle_cue := ""
var jingle_played := ""        # what GameAudio actually started (test hook)
var _result_frames := -1       # physics frames since the result screen began, -1 = none
var _result_gate := 0          # frames before input is accepted
var _fade_wait := -1           # frames left of the jingle fade before the field returns
var _result_latch := false
var result_input_open_frame := -1   # test hooks
var result_advance_frame := -1
var result_choice := ""
var result_boxes_seen: Array = []

static func ms_to_frames(ms: int) -> int:
	return int(ceil(float(ms) * Engine.physics_ticks_per_second / 1000.0))

func _on_battle_done(result: int) -> void:
	last_result = result
	var win := result == BattleModel.Result.WIN
	var ev := "BATTLE_WIN" if win else "GAME_OVER"
	jingle_cue = MusicCue.jingle_for(ev)
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_jingle(ev, {})
		jingle_played = ga.cue.id if ga.cue else ""
	_result_gate = ms_to_frames(BattleModel.r("VICTORY_INPUT_AFTER_MS" if win else "GAME_OVER_INPUT_AFTER_MS"))
	_result_frames = 0
	_result_latch = true
	result_input_open_frame = -1
	result_advance_frame = -1
	result_choice = ""
	result_boxes_seen = []
	if touch:
		touch.set_mode(TouchLayer.Mode.TEXT)     # CONFIRM or a tap anywhere (L4363)
	if win:
		battle_view.result_boxes = BattleText.victory_boxes(battle_model.enemy)
		battle_view.result_box = 0
		result_boxes_seen.append(battle_view.result_boxes[0])
	else:
		battle_view.result_menu = BattleText.game_over_options()
		battle_view.result_menu_visible = false
		battle_view.result_cursor = 0

func _process_result() -> void:
	if _fade_wait >= 0:
		_fade_wait -= 1
		if _fade_wait <= 0:
			_fade_wait = -1
			_return_from_battle()
		return
	if _result_frames < 0 or battle_view == null:
		return
	_result_frames += 1
	var gi := _gi()
	var held: bool = gi != null and gi.held(&"confirm")
	var confirm: bool = gi != null and gi.pressed(&"confirm") and not _result_latch
	if _result_latch and not held:
		_result_latch = false
	var tap := battle_view._select
	battle_view._select = -1
	if _result_frames < _result_gate:
		return                                  # input before the gate is dropped
	if result_input_open_frame < 0:
		result_input_open_frame = _result_frames
	var win := last_result == BattleModel.Result.WIN
	if not win:
		battle_view.result_menu_visible = true
		var n := battle_view.result_menu.size()
		if gi and gi.pressed(&"down"):
			battle_view.result_cursor = (battle_view.result_cursor + 1) % n
		elif gi and gi.pressed(&"up"):
			battle_view.result_cursor = (battle_view.result_cursor + n - 1) % n
		if tap >= 0 and tap < n:
			battle_view.result_cursor = tap
	if not (confirm or tap >= 0):
		return
	if win and battle_view.result_box < battle_view.result_boxes.size() - 1:
		battle_view.result_box += 1
		result_boxes_seen.append(battle_view.result_boxes[battle_view.result_box])
		return
	if not win:
		result_choice = ["SYS_WIPE_WAKE_AT_CHECKPOINT", "SYS_WIPE_LOAD_SAVE"][battle_view.result_cursor]
	_advance_result()

## Advance off the result screen: fade the jingle (data ms), then return. M1 bug: both
## game-over choices return to the field until the checkpoint / load flows are wired.
func _advance_result() -> void:
	result_advance_frame = _result_frames
	_result_frames = -1
	var ms := BattleModel.r("JINGLE_FADE_OUT_MS")
	var ga := get_node_or_null("/root/GameAudio")
	var playing: bool = ga != null and audio_on and ga.player.playing
	if ga and audio_on:
		ga.fade_out(ms / 1000.0)
	_fade_wait = ms_to_frames(ms) if playing else 0
	if _fade_wait <= 0:
		_fade_wait = -1
		_return_from_battle()

func _return_from_battle() -> void:
	var result := last_result
	battle_view.queue_free()
	battle_view = null
	_enter_field()
	battle_finished.emit(result)
