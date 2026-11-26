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

var event_flags := {}
var _pending_formation := ""
var _pending_set_flag := ""
var _pending_lose_cell := Vector2i.ZERO
var _auto_flag := ""

func start(world_node: Node, touch_layer: Node = null, seed_value: int = 0, map_id: String = MAP_ID) -> void:
	world = world_node
	touch = touch_layer
	event_flags = {}
	var gr := get_node_or_null("/root/GameRng")
	rng.seed_with(seed_value if seed_value != 0 else (gr.seed_value if gr else 1), 0x46_50)  # stream "FP"
	text = TextRunner.new()
	text.name = "Text"
	world.add_child(text)
	text.finished.connect(_on_text_done)
	_load_field(map_id)
	_enter_field()
	_maybe_auto_scene()

func _load_field(map_id: String) -> void:
	if field_view != null:
		field_view.queue_free()
		field_view = null
	field_model = FieldModel.new(FieldMap.load_map(map_id))
	field_model.flags = event_flags
	field_view = FieldView.new()
	field_view.name = "Field"
	world.add_child(field_view)
	field_view.setup(field_model)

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
		var op: String = ga.enter_map(field_model.map.id)
		if op == "none":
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
		_tick_battle_end_fade()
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
				_on_trigger(e.trigger)
				return
			"exit":
				_load_field(String(e.exit.to))
				_enter_field()
				_maybe_auto_scene()
				return

var _talk_npc := ""
## The CONFIRM that closes a box or ends a battle must not also act on the field (it would
## re-open the talk). Field CONFIRM waits until the button is released once.
var _confirm_latch := false

func _talk(npc: Dictionary) -> void:
	_talk_npc = String(npc.id)
	_play_beats([String(npc.beat)])

func _play_beats(beats: Array) -> void:
	var rows := []
	for b in beats:
		for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
			if String(r["beat"]) == String(b):
				rows.append(r)
	if rows.is_empty():
		return
	_set_state(&"text")
	var hero := "EDRIC"
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		hero = gs.hero_name()
	text.play(rows, hero)

func _maybe_auto_scene() -> void:
	var a: Dictionary = field_model.map.auto_scene
	if a.is_empty():
		return
	var flag := String(a.get("flag", ""))
	if flag != "" and int(event_flags.get(flag, 0)) != 0:
		return
	_auto_flag = flag
	_play_beats([String(a.get("beat", ""))])

func _on_trigger(t: Dictionary) -> void:
	_talk_npc = String(t.id)
	_pending_lose_cell = field_model.cell + Vector2i(-1, 0)
	_pending_set_flag = String(t.get("set_flag", ""))
	var beats: Array = t.get("beats", [])
	var formation := String(t.get("formation", ""))
	if not beats.is_empty():
		if formation != "":
			_pending_formation = formation
		_play_beats(beats)
		return
	if t.kind == "battle" or formation != "":
		_battle(formation)

func _on_text_done(_choices: Dictionary) -> void:
	if _auto_flag != "":
		event_flags[_auto_flag] = 1
		_auto_flag = ""
	_enter_field()
	talk_finished.emit(_talk_npc)
	if _pending_formation != "":
		var f := _pending_formation
		_pending_formation = ""
		_battle(f)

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
	_end_fade_started = false
	_battle_fade_left = 0
	_jingle_pending = false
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
var _end_fade_started := false
var _battle_fade_left := 0
var _jingle_pending := false

static func ms_to_frames(ms: int) -> int:
	return int(ceil(float(ms) * Engine.physics_ticks_per_second / 1000.0))

func _on_battle_done(result: int) -> void:
	last_result = result
	var win := result == BattleModel.Result.WIN
	var ev := "BATTLE_WIN" if win else "GAME_OVER"
	jingle_cue = MusicCue.jingle_for(ev)
	_result_latch = true
	result_input_open_frame = -1
	result_advance_frame = -1
	result_choice = ""
	result_boxes_seen = []
	_result_frames = -1
	_result_gate = 0
	_jingle_pending = true
	if win:
		battle_view.result_boxes = BattleText.victory_boxes(battle_model.enemy)
		battle_view.result_box = 0
		result_boxes_seen.append(battle_view.result_boxes[0])
		if touch:
			touch.set_mode(TouchLayer.Mode.TEXT)   # G-02: tap-anywhere is victory only
	else:
		battle_view.result_menu = BattleText.game_over_options()
		battle_view.result_menu_visible = false
		battle_view.result_cursor = 0
		if touch:
			touch.set_mode(TouchLayer.Mode.MENU)
			touch.set_items(PackedStringArray(), 0)   # inactive until the 4.0 s gate
	_maybe_start_jingle()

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
		if not battle_view.result_menu_visible:
			battle_view.result_menu_visible = true
			if touch:
				touch.set_mode(TouchLayer.Mode.MENU)
				touch.set_items(battle_view.result_menu, battle_view.result_cursor)
		var n := battle_view.result_menu.size()
		if gi and gi.pressed(&"down"):
			battle_view.result_cursor = (battle_view.result_cursor + 1) % n
		elif gi and gi.pressed(&"up"):
			battle_view.result_cursor = (battle_view.result_cursor + n - 1) % n
		if tap >= 0 and tap < n:
			# first tap on a row only moves the highlight (ThumbColumn already does
			# this; a second tap on the highlighted row injects CONFIRM).
			battle_view.result_cursor = tap
			if touch:
				touch.set_items(battle_view.result_menu, battle_view.result_cursor)
			tap = -1
		if touch:
			touch.column.set_highlight(battle_view.result_cursor)
	# Victory: confirm or TEXT-mode tap-anywhere (injects confirm). Game over: confirm
	# only (sidebar second-tap or A), never tap-anywhere.
	if not confirm:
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
	if result == BattleModel.Result.WIN and _pending_set_flag != "":
		event_flags[_pending_set_flag] = 1
	elif result != BattleModel.Result.WIN and _pending_set_flag != "":
		# Fight 1 only: on a loss, step back west of the column so the trigger can fire again.
		field_model.cell = _pending_lose_cell
		field_model.moving = false
	_pending_set_flag = ""
	_pending_lose_cell = Vector2i.ZERO
	_enter_field()
	battle_finished.emit(result)

## G-03: fade battle music as the last combatant falls, then start M40/M41.
func _tick_battle_end_fade() -> void:
	if battle_model and battle_model.result != BattleModel.Result.NONE and not _end_fade_started:
		_end_fade_started = true
		var ms := BattleModel.r("BATTLE_MUSIC_FADE_OUT_MS")
		var ga := get_node_or_null("/root/GameAudio")
		if ga and audio_on:
			ga.fade_out(ms / 1000.0)
		_battle_fade_left = ms_to_frames(ms) if audio_on else 0
	if _battle_fade_left > 0:
		_battle_fade_left -= 1
		if _battle_fade_left <= 0:
			_battle_fade_left = 0
			_maybe_start_jingle()

func _maybe_start_jingle() -> void:
	if not _jingle_pending:
		return
	if _battle_fade_left > 0:
		return
	var win := last_result == BattleModel.Result.WIN
	var ev := "BATTLE_WIN" if win else "GAME_OVER"
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.play_jingle(ev, {})
		jingle_played = ga.cue.id if ga.cue else ""
	else:
		jingle_played = MusicCue.jingle_for(ev)
	_jingle_pending = false
	_result_gate = ms_to_frames(BattleModel.r("VICTORY_INPUT_AFTER_MS" if win else "GAME_OVER_INPUT_AFTER_MS"))
	_result_frames = 0
	_result_latch = true
