## Headless first-playable test (CI step `playtest`): boots the real game scene with autoloads and
## drives it only through abstract input actions from a new game (no force_map, no hand-set
## flags, no DEV_WARDEN). Path: naming -> caravan road Scene A and fight 1 -> Tamar west gate
## -> Precentor cistern-job boxes (PLACEHOLDER dusk fade until M1-14) -> Scene A dusk lines ->
## walk onto [9,10] (Warden pre-boxes, then the fight), FIGHT (DRAUGHT when low) until the
## battle ends, press CONFIRM through the result screen (VICTORY -> XP/GELD, or the game-over
## menu: its first option). On a win, also confirm the post-fight boxes, fade to night_road
## [3,8] west, play the contract, walk to the shrine trigger, first-save to SAVE_DONE_01,
## and confirm ch1_warden_won is on the slot. Prints PLAYTEST lines; exit 0 = pass.
## Args after "--": seed=<int> (battle RNG stream), max_frames=<int>, expect=win|lose.
## expect=lose is a test-only rig: at Warden battle start only, Edric is set to 1 HP with no
## DRAUGHTs, so the LOSE path (M41, then back to the field) runs through the same game code.
## The road fight is never rigged.
extends Node

var boot: Node
var s: PlaySession
var step := "boot"
var frame := 0
var max_frames := 80000
var seed_value := 7
var _tap := ""            # action pressed last frame, released this frame
var result := -1
var expect := "win"
var end_rounds := 0
var end_party_hp := 0
var end_enemy_hp := 0

func _ready() -> void:
	process_physics_priority = -100      # press before the game reads input this tick
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed_value = int(a.trim_prefix("seed="))
		elif a.begins_with("expect="):
			expect = a.trim_prefix("expect=")
		elif a.begins_with("max_frames="):
			max_frames = int(a.trim_prefix("max_frames="))
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend("user://test_tmp/play_first_playable")
	boot = load("res://src/core/boot.tscn").instantiate()
	# New-game path only: naming, then the road. Do not set force_map or ch1_dusk.
	add_child(boot)

func _on_battle(r: int) -> void:
	result = r
	_log("result screen done, jingle cue=%s played=%s" % [s.jingle_cue, s.jingle_played])

func _log(msg: String) -> void:
	print("PLAYTEST f=%d %s" % [frame, msg])

func _hold(a: StringName, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)

func _tap_action(a: StringName) -> void:
	Input.action_press(a)
	_tap = a

func _release_all() -> void:
	for a in [&"up", &"down", &"left", &"right", &"confirm", &"menu", &"cancel"]:
		Input.action_release(a)

func _advance_text() -> void:
	if s != null and s.state == &"text" and frame % 6 == 0:
		_tap_action(&"confirm")

## Walk one tile at a time. Do not change the held direction mid-step, and
## stop holding when the current tile is the target so we cannot overshoot.
func _walk_to(to: Vector2i) -> bool:
	var m := s.field_model
	# cell is set to the destination at the start of a step. Release as soon as
	# it matches so the landing tick cannot chain another step and overshoot.
	if m.cell == to:
		_release_all()
		return not m.moving
	_hold(&"right", m.cell.x < to.x)
	_hold(&"left", m.cell.x > to.x)
	_hold(&"down", m.cell.x == to.x and m.cell.y < to.y)
	_hold(&"up", m.cell.x == to.x and m.cell.y > to.y)
	return false

func _done(ok: bool, why: String) -> void:
	_release_all()
	_log(("PASS " if ok else "FAIL ") + why)
	get_tree().quit(0 if ok else 1)
	set_physics_process(false)

func _fight_step(next_step: String, rig_lose: bool) -> void:
	if s.state == &"text":
		# Mid-fight SYSTEM box (CH1_TUTORIAL_KO_01) or Warden pre-boxes already closed.
		_advance_text()
		return
	if s.state != &"battle":
		_log("battle end result=%s rounds=%d party_hp=%d enemy_hp=%d jingle=%s" % [["NONE", "WIN", "LOSE"][result if result >= 0 else 0], end_rounds, end_party_hp, end_enemy_hp, s.jingle_played])
		step = next_step
		return
	var bv := s.battle_view
	var bm := s.battle_model
	if bm != null:
		end_rounds = bm.round_no
		end_party_hp = bm.party.hp
		end_enemy_hp = bm.enemy.hp
	if bv == null or bv._show > 0:
		return
	if bv._done:
		if frame % 8 == 0:
			_tap_action(&"confirm")      # result screen: presses before the gate are dropped
		return
	if bm == null:
		return
	if bv.phase == BattleView.PHASE_TARGET:
		_tap_action(&"confirm")          # QC-001: second confirm is the default target
	elif bv.phase == BattleView.PHASE_SPELL:
		_tap_action(&"cancel")           # stay on FIGHT/ITEM, not in the SPELL list
	elif bm.party.hp <= 30 and bm.draughts > 0:
		if String(bm.commands()[bv.cursor].id) != "ITEM":
			_tap_action(&"down")         # skip SPELL/CALL to ITEM
		else:
			_tap_action(&"confirm")
	else:
		_tap_action(&"confirm")

func _physics_process(_d: float) -> void:
	frame += 1
	if frame > max_frames:
		_done(false, "timeout at step " + step)
		return
	if _tap != "":
		Input.action_release(_tap)
		_tap = ""
		return
	match step:
		"boot":
			s = boot.get("session")
			if s != null and (s.state == &"naming" or s.state == &"text"):
				s.rng.seed_with(seed_value, 0x46_50)
				s.battle_finished.connect(_on_battle)
				_log("naming start")
				step = "name_prompt"
		"name_prompt":
			if s.state == &"naming":
				step = "name_menu"
			elif s.state == &"text":
				_advance_text()
			else:
				_done(false, "expected naming prompt, state=%s" % s.state)
		"name_menu":
			_tap_action(&"menu")
			step = "name_confirm"
		"name_confirm":
			if s.naming_model != null and s.naming_model.done:
				step = "name_yes"
			elif s.state == &"naming":
				_tap_action(&"confirm")
			else:
				step = "name_yes"
		"name_yes":
			if s.field_model != null and s.field_model.map.id == "caravan_road" and s.state == &"field":
				_log("field start cell=%s" % s.field_model.cell)
				step = "walk_to_fight"
			elif s.state == &"text":
				_advance_text()
			elif s.field_model != null and s.field_model.map.id == "caravan_road":
				_log("field start cell=%s state=%s" % [s.field_model.cell, s.state])
				step = "opener"
		"opener":
			if s.state == &"text":
				_advance_text()
			elif s.state == &"field" and s.field_model != null:
				_log("opener done flags=%s cell=%s" % [s.event_flags, s.field_model.cell])
				step = "walk_to_fight"
		"walk_to_fight":
			if s.state == &"text":
				_release_all()
				_log("trigger text at cell=%s" % s.field_model.cell)
				step = "scene_a"
			elif s.state == &"battle":
				_release_all()
				_log("road battle start formation=%s" % s.battle_model.formation)
				step = "road_battle"
			else:
				_hold(&"right", s.field_model.cell.x < 37 or s.field_model.moving)
		"scene_a":
			if s.state == &"battle":
				_log("road battle start formation=%s enemy=%s hp=%d party_hp=%d" % [s.battle_model.formation, s.battle_model.enemy.id, s.battle_model.enemy.hp, s.battle_model.party.hp])
				step = "road_battle"
			elif s.state == &"text":
				_advance_text()
			elif s.state == &"field":
				_done(false, "left scene A without a battle, flags=%s" % s.event_flags)
		"road_battle":
			_fight_step("after_road", false)
		"after_road":
			if s.state == &"field" and s.field_view.visible:
				if result != BattleModel.Result.WIN or s.jingle_played != "M40":
					_done(false, "fight 1 result %d jingle %s" % [result, s.jingle_played])
					return
				if int(s.event_flags.get("ch1_fight1_done", 0)) == 0:
					_done(false, "ch1_fight1_done not set")
					return
				_log("road win, walking to the east exit from %s" % s.field_model.cell)
				step = "walk_to_exit"
		"walk_to_exit":
			if s.field_model.map.id == "TAMAR_DEV":
				_release_all()
				step = "arrive"
			else:
				_hold(&"right", true)
		"arrive":
			var arrived := s.field_model
			if arrived.map.id == "TAMAR_DEV" and arrived.cell == Vector2i(2, 6) and arrived.facing == &"right":
				_log("Tamar west gate cell=%s; walking to the Precentor" % arrived.cell)
				step = "walk_to_precentor"
			else:
				_done(false, "Tamar arrival map=%s cell=%s facing=%s (expected TAMAR_DEV (2, 6) right)" % [arrived.map.id, arrived.cell, arrived.facing])
		"walk_to_precentor":
			# [12,9] facing left talks to the Precentor at [11,9]. Around the townswoman at [11,7].
			if s.state == &"text":
				_release_all()
				_advance_text()
			elif _walk_to(Vector2i(12, 9)):
				step = "face_precentor"
		"face_precentor":
			if s.field_model.facing == &"left":
				_log("at Precentor cell=%s facing=left" % s.field_model.cell)
				_tap_action(&"confirm")
				step = "cistern_talk"
			else:
				_tap_action(&"left")
		"cistern_talk":
			if s.state == &"text":
				_advance_text()
			elif int(s.event_flags.get("ch1_dusk", 0)) == 1:
				_log("dusk fade, spawn=%s state=%s" % [s.field_model.cell, s.state])
				step = "dusk_scene"
			elif s.state == &"field":
				_done(false, "cistern-job talk ended without setting ch1_dusk")
		"dusk_scene":
			if s.state == &"text":
				_advance_text()
			elif s.state == &"fade" or s._story_fade_phase != &"":
				# QC-055: wait out the 30f fade-in; Scene A starts after it.
				return
			elif s.state == &"field":
				if int(s.event_flags.get("ch1_dusk_scene_a_seen", 0)) == 0:
					_done(false, "Scene A dusk flag not set")
					return
				if s.field_model.cell != Vector2i(7, 12):
					_done(false, "dusk spawn %s (expected (7, 12))" % s.field_model.cell)
					return
				_log("Scene A dusk done, walking to [9,10]")
				step = "walk_to_warden"
		"walk_to_warden":
			if s.state == &"text":
				_release_all()
				_advance_text()
			elif s.state == &"battle":
				_release_all()
				if expect == "lose" and s.battle_model != null and String(s.battle_model.formation) == "WARDEN_FIGHT":
					s.battle_model.party.hp = 1
					s.battle_model.draughts = 0
				_log("Warden battle start formation=%s enemy=%s hp=%d party_hp=%d" % [s.battle_model.formation, s.battle_model.enemy.id, s.battle_model.enemy.hp, s.battle_model.party.hp])
				step = "warden_battle"
			elif s.field_model.cell.y > 10:
				# Up the N-S street first. x-first along y=12 hits the jars at [9,11].
				_walk_to(Vector2i(7, 10))
			else:
				_walk_to(Vector2i(9, 10))
		"warden_battle":
			_fight_step("after_warden", expect == "lose")
		"after_warden":
			# Win path: hymn / Orrin / hero boxes, then fade to night_road [3,8] west.
			if expect == "lose":
				if s.state == &"text":
					_advance_text()
					return
				if s.state == &"field" and s.field_view.visible:
					var gate := PlaySession.ms_to_frames(BattleModel.r("GAME_OVER_INPUT_AFTER_MS"))
					_log("result input opened at frame %d of the result screen (gate %d), advanced at %d, boxes=%s choice=%s cell=%s flags=%s" % [s.result_input_open_frame, gate, s.result_advance_frame, s.result_boxes_seen, s.result_choice, s.field_model.cell, s.event_flags])
					if s.result_input_open_frame != gate or s.result_advance_frame < gate:
						_done(false, "result input gate")
					elif s.result_choice != "SYS_WIPE_WAKE_AT_CHECKPOINT":
						_done(false, "game over choice " + s.result_choice)
					elif not _playtime_restored_from_checkpoint():
						_done(false, "QC-046 playtime not restored from checkpoint")
					elif s.field_model.cell != Vector2i(8, 11):
						_done(false, "WAKE cell %s (expected (8, 11))" % s.field_model.cell)
					elif result == BattleModel.Result.LOSE and s.jingle_played == "M41":
						_done(true, "lose, M41 played, back on the field cell=%s" % s.field_model.cell)
					else:
						_done(false, "battle result %d jingle %s (expected lose, M41)" % [result, s.jingle_played])
				return
			if s.state == &"text":
				_advance_text()
				if s.field_model != null and s.field_model.map != null and s.field_model.map.id == "night_road":
					if not _win_gates():
						return
					step = "night_contract"
				return
			if s.state == &"fade" or s._story_fade_phase != &"":
				return
			if s.state == &"field" and s.field_model != null and s.field_model.map.id == "night_road":
				if not _win_gates():
					return
				step = "night_contract"
		"night_contract":
			if s.state == &"text":
				_advance_text()
			elif s.state == &"field":
				_log("contract done, walking to shrine column [40,8] cell=%s" % s.field_model.cell)
				step = "walk_shrine"
		"walk_shrine":
			# Whispers on the mist cores are auto boxes; advance those here.
			# The shrine column fires on landing at x 40. Do not confirm through
			# that scene in this step (fresh49: flags were set, then shrine_scene
			# failed because the boxes had already closed).
			if s.state == &"text":
				_release_all()
				var kind := _night_road_text_kind()
				if kind == "scene":
					_log("shrine scene opened at %s key=%s" % [s.field_model.cell, _box_key()])
					step = "shrine_scene"
					return
				if kind == "save":
					_log("shrine save opened at %s key=%s" % [s.field_model.cell, _box_key()])
					step = "shrine_save"
					return
				_advance_text()
			elif s.state == &"field":
				if _walk_to(Vector2i(40, 8)):
					_log("at shrine trigger cell=%s" % s.field_model.cell)
					step = "shrine_scene"
		"shrine_scene":
			if s.state == &"text":
				var mode := String(s.text.model.current().get("mode", ""))
				var key := String(s.text.model.current().get("key", ""))
				if mode == "choice" or key == "CH1_FIRST_SAVE_01":
					step = "shrine_save"
					return
				_advance_text()
			elif s.state == &"field":
				if s.field_model.cell == Vector2i(40, 8) and int(s.event_flags.get("ch1_shrine_scene_a_done", 0)) == 0:
					return
				_done(false, "shrine scene did not open at %s flags=%s" % [s.field_model.cell, s.event_flags])
		"shrine_save":
			if s.state == &"text":
				var mode := String(s.text.model.current().get("mode", ""))
				var key := String(s.text.model.current().get("key", ""))
				if mode == "choice" or key == "CH1_FIRST_SAVE_01":
					if s.text.model.choice_cursor != 0:
						s.text.model.choice_cursor = 0
					if frame % 6 == 0:
						_tap_action(&"confirm")
				else:
					_advance_text()
					if key == "SAVE_DONE_01":
						_log("SAVE_DONE_01")
			elif s.state == &"field":
				var gs2 := get_node_or_null("/root/GameSave")
				var slot := String(gs2.newest_manual_slot()) if gs2 and gs2.has_method("newest_manual_slot") else ""
				var won := 0
				if slot != "" and gs2.has_method("read"):
					var r: Dictionary = gs2.read(slot)
					if r.get("ok", false) and r.get("data", {}) is Dictionary:
						won = int(r.data.get("event_flags", {}).get("ch1_warden_won", 0))
				if slot == "" or won != 1:
					_done(false, "shrine slot missing flag slot=%s won=%s" % [slot, won])
				elif _has_checkpoint():
					_done(false, "checkpoint still present after shrine save")
				elif not _east_edge_solid():
					_done(false, "east exit opened after shrine save cell=%s flags=%s" % [s.field_model.cell, s.event_flags])
				else:
					_done(true, "win, M40, night_road shrine save slot=%s cell=%s flags=%s" % [slot, s.field_model.cell, s.event_flags])

func _east_edge_solid() -> bool:
	if s == null or s.field_model == null:
		return false
	for y in range(6, 10):
		if not s.field_model.map.blocked(Vector2i(47, y), s.event_flags):
			return false
	return true

func _box_key() -> String:
	if s == null or s.text == null or s.text.model == null:
		return ""
	return String(s.text.model.current().get("key", ""))

## "scene" = CH1_SCENE_A_SHRINE_*; "save" = first-save / SAVE_DONE; "" = whisper or other.
func _night_road_text_kind() -> String:
	if s == null or s.state != &"text" or s.text == null or s.text.model == null:
		return ""
	var key := _box_key()
	var mode := String(s.text.model.current().get("mode", ""))
	if mode == "choice" or key in PackedStringArray(["CH1_FIRST_SAVE_01", "SAVE_DONE_01", "SAVE_FAIL_01", "CH1_FIRST_QUIT_01", "SAVE_PROMPT_01"]):
		return "save"
	if key.begins_with("CH1_SCENE_A_SHRINE"):
		return "scene"
	return ""

func _win_gates() -> bool:
	var gate := PlaySession.ms_to_frames(BattleModel.r("VICTORY_INPUT_AFTER_MS"))
	_log("result input opened at frame %d of the result screen (gate %d), advanced at %d, boxes=%s choice=%s cell=%s map=%s flags=%s" % [s.result_input_open_frame, gate, s.result_advance_frame, s.result_boxes_seen, s.result_choice, s.field_model.cell, s.field_model.map.id, s.event_flags])
	if s.result_input_open_frame != gate or s.result_advance_frame < gate:
		_done(false, "result input gate")
		return false
	if str(s.result_boxes_seen) != str([PackedStringArray(["VICTORY"]), PackedStringArray(["135 XP", "90 GELD"])]):
		_done(false, "victory boxes " + str(s.result_boxes_seen))
		return false
	if int(s.event_flags.get("ch1_warden_down", 0)) == 0:
		_done(false, "Orrin flag ch1_warden_down not set")
		return false
	if int(s.event_flags.get("ch1_warden_won", 0)) == 0:
		_done(false, "ch1_warden_won not set")
		return false
	if _has_checkpoint():
		_done(false, "checkpoint still present after the win (CC-03)")
		return false
	if result != BattleModel.Result.WIN or s.jingle_played != "M40":
		_done(false, "battle result %d jingle %s (expected win, M40)" % [result, s.jingle_played])
		return false
	return true

func _has_checkpoint() -> bool:
	var gs := get_node_or_null("/root/GameSave")
	return gs != null and gs.has_method("has_checkpoint") and bool(gs.has_checkpoint())

## QC-046: WAKE must restore the checkpoint playtime, not restart from launch.
func _playtime_restored_from_checkpoint() -> bool:
	var gs := get_node_or_null("/root/GameSave")
	var clock := get_node_or_null("/root/GameClock")
	if gs == null or clock == null or not gs.has_method("load_checkpoint"):
		return false
	var ck: Dictionary = gs.load_checkpoint()
	if not ck.get("ok", false):
		return false
	var saved := int(ck.data.get("playtime_frames", -1))
	var now := int(clock.frame)
	# apply_state sets the clock to the snapshot; a couple of ticks may land after.
	if now < saved or now > saved + 8:
		_log("playtime clock=%d saved=%d" % [now, saved])
		return false
	_log("playtime restored clock=%d saved=%d" % [now, saved])
	return true
