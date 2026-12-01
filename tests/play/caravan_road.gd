## Headless caravan-road playtest (M1-32). Boots the real game (naming is the new-game
## default), confirms the PLACEHOLDER name, walks the road through Scene A and fight 1,
## and arrives at Tamar's west gate. Drive only through abstract input actions.
## Args after "--": seed=<int>, max_frames=<int>, expect=win (default).
extends Node

var boot: Node
var s: PlaySession
var step := "boot"
var frame := 0
var max_frames := 30000
var seed_value := 7
var _tap := ""
var result := -1

func _ready() -> void:
	process_physics_priority = -100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			seed_value = int(a.trim_prefix("seed="))
		elif a.begins_with("max_frames="):
			max_frames = int(a.trim_prefix("max_frames="))
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("isolate_backend"):
		gs.isolate_backend("user://test_tmp/play_caravan_road")
	boot = load("res://src/core/boot.tscn").instantiate()
	# Leave force_map empty: new-game path is naming -> caravan_road.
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

func _done(ok: bool, why: String) -> void:
	_release_all()
	_log(("PASS " if ok else "FAIL ") + why)
	get_tree().quit(0 if ok else 1)
	set_physics_process(false)

func _advance_text() -> void:
	if s != null and s.state == &"text" and frame % 6 == 0:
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
				# Opener already finished (or no boxes). Unlikely on first visit.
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
				_log("battle start formation=%s" % s.battle_model.formation)
				step = "battle"
			else:
				_hold(&"right", s.field_model.cell.x < 37 or s.field_model.moving)
		"scene_a":
			if s.state == &"battle":
				_log("battle start formation=%s enemy=%s hp=%d party_hp=%d" % [s.battle_model.formation, s.battle_model.enemy.id, s.battle_model.enemy.hp, s.battle_model.party.hp])
				step = "battle"
			elif s.state == &"text":
				_advance_text()
			elif s.state == &"field":
				# Text ended without a fight — fail loud.
				_done(false, "left scene A without a battle, flags=%s" % s.event_flags)
		"battle":
			if s.state == &"text":
				# Mid-fight SYSTEM box (CH1_TUTORIAL_KO_01 after the first KO).
				_advance_text()
				return
			if s.state != &"battle":
				_log("battle end result=%s jingle=%s cell=%s" % [["NONE", "WIN", "LOSE"][result if result >= 0 else 0], s.jingle_played, s.field_model.cell])
				step = "after_fight"
				return
			var bv := s.battle_view
			if bv == null or bv._show > 0:
				return
			if bv._done:
				if frame % 8 == 0:
					_tap_action(&"confirm")
				return
			var bm := s.battle_model
			if bv.phase == BattleView.PHASE_TARGET:
				_tap_action(&"confirm")
			elif bv.phase == BattleView.PHASE_SPELL:
				_tap_action(&"cancel")           # stay on FIGHT/ITEM, not in the SPELL list
			elif bm.party.hp <= 30 and bm.draughts > 0:
				if String(bm.commands()[bv.cursor].id) != "ITEM":
					_tap_action(&"down")         # skip SPELL/CALL to ITEM
				else:
					_tap_action(&"confirm")
			else:
				_tap_action(&"confirm")
		"after_fight":
			if s.state == &"field" and s.field_view.visible:
				if result != BattleModel.Result.WIN or s.jingle_played != "M40":
					_done(false, "fight 1 result %d jingle %s" % [result, s.jingle_played])
					return
				if int(s.event_flags.get("ch1_fight1_done", 0)) == 0:
					_done(false, "ch1_fight1_done not set")
					return
				_log("win, walking to the east exit from %s" % s.field_model.cell)
				step = "walk_to_exit"
		"walk_to_exit":
			if s.field_model.map.id == "TAMAR_DEV":
				_release_all()
				step = "arrive"
			else:
				_hold(&"right", true)
		"arrive":
			var m := s.field_model
			if m.map.id == "TAMAR_DEV" and m.cell == Vector2i(2, 6) and m.facing == &"right":
				_done(true, "arrived Tamar west gate cell=%s facing=%s flags=%s" % [m.cell, m.facing, s.event_flags])
			else:
				_done(false, "Tamar arrival map=%s cell=%s facing=%s (expected TAMAR_DEV (2, 6) right)" % [m.map.id, m.cell, m.facing])
