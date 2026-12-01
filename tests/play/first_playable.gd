## Headless first-playable test (CI step `playtest`): boots the real game scene with autoloads and
## drives it only through abstract input actions (as a player would): walk to the well girl, talk
## to the end, set dusk, walk onto the Warden trigger (pre-boxes, then the fight), FIGHT (DRAUGHT
## when low) until the battle ends,
## press CONFIRM through the result screen (VICTORY -> XP/GELD, or the game-over menu: its
## first option), and check the input gate, the result words and that the game is back on the
## field. Prints PLAYTEST lines; exit 0 = pass.
## Args after "--": seed=<int> (battle RNG stream), max_frames=<int>, expect=win|lose.
## expect=lose is a test-only rig: at battle start Edric is set to 1 HP with no DRAUGHTs, so the
## LOSE path (M41, then back to the field) runs through the same game code.
extends Node

var boot: Node
var s: PlaySession
var step := "boot"
var frame := 0
var max_frames := 20000
var seed_value := 7
var _tap := ""            # action pressed last frame, released this frame
var talked := false
var result := -1
var talk_frames := 0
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
	boot.force_map = "TAMAR_DEV"    # existing Tamar playtests skip naming and the road
	add_child(boot)

func _on_talk(id: String) -> void:
	talked = true
	_log("talk finished npc=" + id)

func _on_battle(r: int) -> void:
	result = r
	_log("result screen done, jingle cue=%s" % s_jingle())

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
	for a in [&"up", &"down", &"left", &"right", &"confirm"]:
		Input.action_release(a)

func _done(ok: bool, why: String) -> void:
	_release_all()
	_log(("PASS " if ok else "FAIL ") + why)
	get_tree().quit(0 if ok else 1)
	set_physics_process(false)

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
			if s != null and s.field_model != null:
				s.rng.seed_with(seed_value, 0x46_50)
				s.talk_finished.connect(_on_talk)
				s.battle_finished.connect(_on_battle)
				_log("field start cell=%s map=%s" % [s.field_model.cell, s.field_model.map.id])
				step = "walk_to_npc"
		"walk_to_npc":
			var m := s.field_model
			if m.cell.y > 9:
				_hold(&"up", true)
			else:
				_hold(&"up", false)
				if m.cell == Vector2i(7, 9) and not m.moving:
					_tap_action(&"right")
					step = "face_npc"
		"face_npc":
			if s.field_model.facing == &"right":
				_log("at npc cell=%s facing=right" % s.field_model.cell)
				_tap_action(&"confirm")
				step = "talk"
		"talk":
			if s.state == &"text":
				talk_frames += 1
				if talk_frames % 6 == 0:
					_tap_action(&"confirm")
			elif talked:
				_log("talk shown keys=%s" % [s.text.model.shown_keys])
				s.event_flags["ch1_dusk"] = 1
				step = "walk_to_trigger"
		"walk_to_trigger":
			var m := s.field_model
			if s.state == &"text":
				_release_all()
				if frame % 6 == 0:
					_tap_action(&"confirm")
			elif s.state == &"battle":
				_release_all()
				if expect == "lose":
					s.battle_model.party.hp = 1
					s.battle_model.draughts = 0
				_log("battle start formation=%s enemy=%s hp=%d party_hp=%d" % [s.battle_model.formation, s.battle_model.enemy.id, s.battle_model.enemy.hp, s.battle_model.party.hp])
				step = "battle"
			elif m.cell.y < 10:
				_hold(&"right", false); _hold(&"down", true)
			else:
				_hold(&"down", false); _hold(&"right", m.cell.x < 9)
		"battle":
			if s.state != &"battle":
				# QC-037 clears battle_model on return to the field; use the last live snapshot.
				_log("battle end result=%s rounds=%d party_hp=%d enemy_hp=%d" % [["NONE", "WIN", "LOSE"][result], end_rounds, end_party_hp, end_enemy_hp])
				step = "after"
				return
			var bv := s.battle_view
			var bm := s.battle_model
			# Snapshot while the model is still live, including the result screen.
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
		"after":
			if s.state == &"field" and s.field_view.visible:
				var want := BattleModel.Result.LOSE if expect == "lose" else BattleModel.Result.WIN
				var cue := "M41" if expect == "lose" else "M40"
				var gate := PlaySession.ms_to_frames(BattleModel.r("VICTORY_INPUT_AFTER_MS" if expect == "win" else "GAME_OVER_INPUT_AFTER_MS"))
				_log("result input opened at frame %d of the result screen (gate %d), advanced at %d, boxes=%s choice=%s" % [s.result_input_open_frame, gate, s.result_advance_frame, s.result_boxes_seen, s.result_choice])
				if s.result_input_open_frame != gate or s.result_advance_frame < gate:
					_done(false, "result input gate")
				elif expect == "win" and str(s.result_boxes_seen) != str([PackedStringArray(["VICTORY"]), PackedStringArray(["135 XP", "90 GELD"])]):
					_done(false, "victory boxes " + str(s.result_boxes_seen))
				elif expect == "lose" and s.result_choice != "SYS_WIPE_WAKE_AT_CHECKPOINT":
					_done(false, "game over choice " + s.result_choice)
				elif expect == "lose" and not _playtime_restored_from_checkpoint():
					_done(false, "QC-046 playtime not restored from checkpoint")
				elif result == want and s.jingle_played == cue:
					_done(true, "%s, %s played, back on the field cell=%s" % [expect, cue, s.field_model.cell])
				else:
					_done(false, "battle result %d jingle %s (expected %s, %s)" % [result, s.jingle_played, expect, cue])

func s_jingle() -> String:
	var b := get_tree().root.find_child("Session", true, false)
	return "%s started=%s" % [String(b.jingle_cue), String(b.jingle_played)] if b else "?"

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

