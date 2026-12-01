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

const MAP_ID := "TAMAR_DEV"          # dev/playtest: skip naming, start on Tamar
const NEW_GAME_MAP := "caravan_road"  # new game: naming screen, then the road
const SCREEN_FADE := preload("res://src/game/screen_fade.gd")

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
var _battle_map_id := ""  # map the current/last fight started on (QC-016)
var audio_on := true

var event_flags := {}
var _pending_formation := ""
var _pending_set_flag := ""
var _pending_lose_cell := Vector2i.ZERO
var _pending_seen_flag := ""
var _auto_flag := ""
var _naming_confirming := false
var _naming_prompt := false  # CH1_NAMING_01 plays before the grid (Pass 7 §7 Ch 1 §1)
var _naming_readon := false   # CH1_NAMING_03/04 after YES only (SG-13)
var naming_view: NamingView
var naming_model: NamingModel
var party_hp := 0
var party_max_hp := 0
var party_xp := 0
var party_level := 0
var level_up_message := ""
var _xp_awarded := false
var mp_charges: Array = []     # per spell level, refilled on a fight-1 soft loss
var pre_fight_sample := -1     # test hook: M01 sample saved before fight 1
var resumed_sample := -1       # test hook: sample M01 was resumed at
var _pre_fight_cue := ""
var _pre_fight_state := "Fresh"
var _soft_loss_done := false
var _soft_loss_ready := false   # action log (and KO_01) finished
var _soft_loss_ko := false      # KO_01 is up before the fade
var _soft_loss_phase := &""     # fade_out / black / fade_in
var _soft_loss_left := 0
var _screen_fade: Node2D
var _battle_tutorial := false
var _tutorial_queue: PackedStringArray = PackedStringArray()
var _tutorial_kind := ""
## M1-13 shop (SG-07, rulings 12:08 / 12:14 PT). Purse and bag mirror GameSave.live.
var geld := 0
var items: Array = []          # [[item_id, count]] (SaveState shape)
var shop_model: ShopModel
var shop_view: ShopView
var shop_phase := &""          # intro / list / reply / farewell
var _shop_latch := false       # CONFIRM/CANCEL that closed a box must be released first
var _shop_lock_left := 0       # QC-030 / SG-16: frames to ignore after a box closes (PLACEHOLDER)
var _shop_select := -1

func start(world_node: Node, touch_layer: Node = null, seed_value: int = 0, map_id: String = "") -> void:
	world = world_node
	touch = touch_layer
	event_flags = {}
	var gs := _gs()
	if gs and gs.has_method("bind_event_flags"):
		gs.bind_event_flags(event_flags)
	var gr := get_node_or_null("/root/GameRng")
	rng.seed_with(seed_value if seed_value != 0 else (gr.seed_value if gr else 1), 0x46_50)  # stream "FP"
	text = TextRunner.new()
	text.name = "Text"
	world.add_child(text)
	text.finished.connect(_on_text_done)
	# M1-21a: no suspend state_provider. Shrine and checkpoint call capture_state directly.
	_init_party()
	_init_purse()
	if map_id == "":
		_start_naming()
	else:
		_load_field(map_id)
		_enter_field()
		_maybe_auto_scene()

## Map to load after SUSPEND_FAIL_01. "" means the naming screen (normal boot).
var _after_suspend_fail_map := "__none__"

func _gs() -> Node:
	return get_node_or_null("/root/GameSave")

func _bind_state_provider() -> void:
	var gs := _gs()
	if gs:
		gs.state_provider = capture_state

## True when apply_state actually put us back in the saved screen.
func _resume_applied(resume: Dictionary) -> bool:
	if resume.get("_battle") is Dictionary:
		return _is_live_battle()
	if resume.get("_result") is Dictionary or String(resume.get("screen", "")) == "result":
		return battle_view != null and _result_frames >= 0
	if String(resume.get("screen", "")) == "text":
		return text != null and text.model != null and text.model.active()
	if String(resume.get("screen", "")) == "naming":
		return state == &"naming"
	return field_model != null and battle_model == null

## QC-038: formation, map and text keys named by the suspend must exist in this build.
func resume_targets_ok(data: Dictionary) -> bool:
	var screen := String(data.get("screen", "field"))
	var map_id := String(data.get("map", ""))
	if screen != "naming" and map_id != "":
		var maps: Dictionary = DataTables.table("res://data/maps/field_maps.csv")
		if not maps.has(map_id):
			return false
		var file := String(maps[map_id].get("file", ""))
		if file == "" or not FileAccess.file_exists(file):
			return false
	if data.get("_battle") is Dictionary:
		var fid := String(data["_battle"].get("formation", ""))
		if fid == "" or not DataTables.table(BattleModel.FORMATIONS).has(fid):
			return false
	if data.get("_result") is Dictionary:
		var rid := String(data["_result"].get("formation", ""))
		if rid != "" and not DataTables.table(BattleModel.FORMATIONS).has(rid):
			return false
	if data.get("_text") is Dictionary:
		var strings: Dictionary = DataTables.table("res://data/text/strings_en.csv")
		for k in data["_text"].get("keys", []):
			if not strings.has(String(k)):
				return false
	return true

## A failed resume must not keep any of the suspend body (QC-038).
func _boot_fresh_after_suspend_fail(map_id: String) -> void:
	var gs := _gs()
	if gs:
		gs.live = SaveState.empty()
		if gs.has_method("bind_event_flags"):
			event_flags = {}
			gs.bind_event_flags(event_flags)
	_init_party()
	_init_purse()
	_after_suspend_fail_map = map_id
	_play_keys(["SUSPEND_FAIL_01"])

func _exit_tree() -> void:
	var gs := _gs()
	if gs and gs.state_provider.is_valid() and gs.state_provider.get_object() == self:
		gs.state_provider = Callable()

func _starting_gear() -> Dictionary:
	var t := "res://data/stats/start.csv"
	return {
		"weapon": String(DataTables.row(t, "EDRIC_WEAPON").value),
		"armor": String(DataTables.row(t, "EDRIC_ARMOR").value),
		"helm": String(DataTables.row(t, "EDRIC_HELM").value),
	}

## Pass 11 §5 body for suspend / shrine / checkpoint. Facing is stored as an extra
## key (the bible lists position and map, not facing); needed to resume a walk.
func capture_state() -> Dictionary:
	if state == &"battle":
		_copy_battle_party_back()
	_sync_party_save()
	_sync_purse_save()
	var d := SaveState.empty()
	var gs := _gs()
	if gs and gs.live is Dictionary and not gs.live.is_empty():
		for k in d.keys():
			if not gs.live.has(k):
				continue
			var v = gs.live[k]
			d[k] = v.duplicate(true) if typeof(v) == TYPE_ARRAY or typeof(v) == TYPE_DICTIONARY else v
	d["hero_name"] = gs.hero_name() if gs and gs.has_method("hero_name") else String(d.get("hero_name", "EDRIC"))
	if d["hero_name"] == "":
		d["hero_name"] = "EDRIC"
	d["geld"] = geld
	d["items"] = items.duplicate(true)
	d["event_flags"] = event_flags.duplicate(true)
	if int(d.get("chapter", 0)) <= 0:
		d["chapter"] = 1
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		d["playtime_frames"] = int(clock.frame)
	if field_model != null and field_model.map != null:
		d["map"] = field_model.map.id
		d["position"] = [field_model.cell.x, field_model.cell.y]
		d["facing"] = String(field_model.facing)
	var gear: Dictionary = _starting_gear()
	if gs and gs.live is Dictionary and gs.live.get("party") is Array and not gs.live.party.is_empty():
		var pg = gs.live.party[0].get("gear", {})
		if pg is Dictionary and not pg.is_empty():
			gear = pg.duplicate(true)
	d["party"] = [{
		"id": "EDRIC",
		"level": party_level,
		"xp": party_xp,
		"hp": party_hp,
		"mp_charges": mp_charges.duplicate(),
		"gear": gear,
	}]
	d["screen"] = String(state)
	d["_rng"] = rng.export_parts()  # SG-22: four uint32s, exact through JSON
	# QC-035: a mid-fight box still snapshots the live fight (result == NONE).
	# QC-037: a finished battle is not live; snapshot the result screen, never
	# write `_battle` after the fight has ended.
	if _is_live_battle():
		d["_battle"] = _capture_battle()
		d["screen"] = "battle"
	elif _is_result_screen():
		d["_result"] = _capture_result()
		d["screen"] = "result"
	elif state == &"text" and text != null and text.model != null and text.model.active():
		d["_text"] = _capture_text()
	return d

## SG-18: enough to reopen the same run at the box that was open.
func _capture_text() -> Dictionary:
	var keys: Array = []
	for r in text.model.rows:
		keys.append(String(r.get("key", "")))
	return {
		"keys": keys,
		"index": int(text.model.index),
		"shrine_open": _shrine_open,
		"shrine_followup": _shrine_followup,
		"auto_flag": _auto_flag,
		"talk_npc": _talk_npc,
		"pending_formation": _pending_formation,
		"pending_seen_flag": _pending_seen_flag,
		"pending_set_flag": _pending_set_flag,
		"battle_tutorial": _battle_tutorial,
		"tutorial_kind": _tutorial_kind,
		"pending_first_quit": _pending_first_quit,
	}

func _capture_battle() -> Dictionary:
	var foes: Array = []
	for e in battle_model.enemies:
		foes.append({
			"slot": int(e.get("slot", 0)),
			"hp": int(e.get("hp", 0)),
			"glowing": bool(e.get("glowing", false)),
			"asleep": int(e.get("asleep", 0)),
		})
	return {
		"formation": String(battle_model.formation),
		"round_no": int(battle_model.round_no),
		"party_hp": int(battle_model.party.hp),
		"mp_charges": battle_model.mp_charges.duplicate(),
		"draughts": int(battle_model.draughts),
		"brace_rounds": int(battle_model.brace_rounds),
		"enemies": foes,
	}

## Restore a Pass 11 §5 body. Suspend is already deleted by GameSave.load_suspend
## (cleared as soon as it's loaded; cannot be loaded twice).
func apply_state(data: Dictionary) -> void:
	var d: Dictionary = data.duplicate(true)
	var gs := _gs()
	event_flags = d.get("event_flags", {}).duplicate(true) if d.get("event_flags") is Dictionary else {}
	if gs:
		if gs.live.is_empty():
			gs.live = SaveState.empty()
		for k in d.keys():
			if String(k).begins_with("_"):
				continue
			gs.live[k] = d[k]
		if gs.has_method("bind_event_flags"):
			gs.bind_event_flags(event_flags)
		if d.get("hero_name", "") != "" and gs.has_method("set_hero_name"):
			gs.set_hero_name(String(d.hero_name))
	geld = int(d.get("geld", 0))
	items = d.get("items", []).duplicate(true) if d.get("items") is Array else []
	_sync_purse_save()
	var pty: Array = d.get("party", [])
	if pty.is_empty():
		_init_party()
	else:
		var m: Dictionary = pty[0]
		party_level = int(m.get("level", BattleModel.r("WARDEN_PARTY_LEVEL")))
		party_xp = int(m.get("xp", PartyStats.starting_xp()))
		party_max_hp = PartyStats.stat("EDRIC", party_level, "hp")
		party_hp = int(m.get("hp", party_max_hp))
		mp_charges = m.get("mp_charges", []).duplicate() if m.get("mp_charges") is Array else []
		if mp_charges.is_empty():
			_init_party()
			party_hp = int(m.get("hp", party_hp))
		_sync_party_save()
	var rng_st = d.get("_rng", [])
	if rng_st is Array and rng_st.size() >= 2:
		rng.import_parts(rng_st)
	var screen := String(d.get("screen", "field"))
	var map_id := String(d.get("map", ""))
	if screen == "naming" or (map_id == "" and not d.has("_battle")):
		_start_naming()
		_music_resume(screen, map_id)
		return
	var pos: Array = d.get("position", [0, 0])
	var arrival := Vector2i(int(pos[0]), int(pos[1])) if pos.size() >= 2 else Vector2i(-1, -1)
	var facing := String(d.get("facing", ""))
	_load_field(map_id, arrival, facing)
	_enter_field()
	# M1-21a: shrine slots and checkpoints restore the field. Suspend resume is M1-21b.
	_music_resume("field", map_id)

## SG-18: reopen the run at the box that was open, retyped from character 0.
## Dismissed boxes are not shown; their effects already live in the saved body.
## A hold counts as a box. Battles keep the round-start rule (not handled here).
func _resume_text(snap: Dictionary) -> void:
	_shrine_open = bool(snap.get("shrine_open", false))
	_shrine_followup = String(snap.get("shrine_followup", ""))
	_auto_flag = String(snap.get("auto_flag", ""))
	_talk_npc = String(snap.get("talk_npc", ""))
	_pending_formation = String(snap.get("pending_formation", ""))
	_pending_seen_flag = String(snap.get("pending_seen_flag", ""))
	_pending_set_flag = String(snap.get("pending_set_flag", ""))
	_battle_tutorial = bool(snap.get("battle_tutorial", false))
	_tutorial_kind = String(snap.get("tutorial_kind", ""))
	_pending_first_quit = bool(snap.get("pending_first_quit", false))
	var keys: Array = snap.get("keys", [])
	if keys.is_empty():
		return
	var by := {}
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		by[String(r["key"])] = r
	var rows: Array = []
	for k in keys:
		if by.has(String(k)):
			rows.append(by[String(k)])
	if rows.is_empty():
		return
	var hero := "EDRIC"
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		hero = gs.hero_name()
	_set_state(&"text")
	text.play(rows, hero)
	var idx := clampi(int(snap.get("index", 0)), 0, rows.size() - 1)
	for _i in idx:
		text.model._next()
	_raise_text()

func _music_resume(screen: String, map_id: String) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga == null or not audio_on:
		return
	if screen == "naming":
		ga.music_event("screen:naming")
		return
	var kind := ""
	var row: Dictionary = DataTables.table("res://data/maps/map_kinds.csv").get(map_id, {})
	if not row.is_empty():
		kind = String(row.get("kind", ""))
	if kind == "shrine" or kind == "save_point" or screen == "text" and _shrine_open:
		ga.music_event("resume:shrine")

func _resume_battle(snap: Dictionary) -> void:
	_skip_pre_boss_checkpoint = true
	_battle(String(snap.get("formation", "")))
	_skip_pre_boss_checkpoint = false
	if battle_model == null:
		return
	battle_model.round_no = int(snap.get("round_no", 0))
	battle_model.party.hp = int(snap.get("party_hp", battle_model.party.hp))
	party_hp = int(battle_model.party.hp)
	if snap.get("mp_charges") is Array:
		battle_model.mp_charges = snap.mp_charges.duplicate()
		mp_charges = snap.mp_charges.duplicate()
	battle_model.draughts = int(snap.get("draughts", battle_model.draughts))
	battle_model.brace_rounds = int(snap.get("brace_rounds", 0))
	var foes: Array = snap.get("enemies", [])
	for f in foes:
		for e in battle_model.enemies:
			if int(e.get("slot", -1)) == int(f.get("slot", -2)):
				e.hp = int(f.get("hp", e.hp))
				e.glowing = bool(f.get("glowing", false))
				e.asleep = int(f.get("asleep", 0))
				break
	if battle_view:
		battle_view.setup(battle_model)
		# Re-issue any pending battle box at the command prompt (QC-035 / 14:30).
		if battle_view.has_method("_maybe_tutorial"):
			battle_view._maybe_tutorial()

func _is_live_battle() -> bool:
	return battle_model != null and battle_model.result == BattleModel.Result.NONE

func _is_result_screen() -> bool:
	if battle_view == null:
		return false
	if _result_frames >= 0:
		return true
	if battle_model != null and battle_model.result != BattleModel.Result.NONE:
		return true
	return not battle_view.result_boxes.is_empty() or battle_view.result_menu_visible

var _result_formation := ""

func _capture_result() -> Dictionary:
	var boxes: Array = []
	if battle_view:
		boxes = _plain_boxes(battle_view.result_boxes)
	var formation := String(battle_model.formation) if battle_model != null else _result_formation
	return {
		"last_result": int(last_result),
		"xp_awarded": _xp_awarded,
		"formation": formation,
		"result_box": int(battle_view.result_box) if battle_view else 0,
		"result_boxes": boxes,
		"result_choice": result_choice,
	}

func _plain_boxes(boxes: Array) -> Array:
	var out: Array = []
	for b in boxes:
		var row: Array = []
		for line in b:
			row.append(String(line))
		out.append(row)
	return out

func _resume_result(snap: Dictionary) -> void:
	if field_view:
		field_view.visible = false
	last_result = int(snap.get("last_result", BattleModel.Result.WIN))
	_xp_awarded = bool(snap.get("xp_awarded", last_result == BattleModel.Result.WIN))
	result_choice = String(snap.get("result_choice", ""))
	battle_view = BattleView.new()
	battle_view.name = "Battle"
	battle_view.touch = touch
	world.add_child(battle_view)
	_raise_text()
	battle_view._done = true
	var boxes: Array = snap.get("result_boxes", [])
	battle_view.result_boxes = []
	for b in boxes:
		var row := PackedStringArray()
		for line in b:
			row.append(String(line))
		battle_view.result_boxes.append(row)
	battle_view.result_box = int(snap.get("result_box", 0))
	result_boxes_seen = []
	if battle_view.result_box >= 0 and battle_view.result_box < battle_view.result_boxes.size():
		result_boxes_seen.append(battle_view.result_boxes[battle_view.result_box])
	_result_formation = String(snap.get("formation", ""))
	_set_state(&"battle")
	_result_latch = true
	_jingle_pending = true
	_maybe_start_jingle()

var _skip_pre_boss_checkpoint := false
var _shrine_open := false

## A-01 / Pass 11 §5: write the Ch 1 Warden checkpoint at the well, just before
## the fight. Top-up mutates the snapshot (and live HP) inside write_checkpoint /
## apply_checkpoint_topup. The GIRL / SYSTEM boxes are M1-29.
func _write_pre_boss_checkpoint(boss_id: String) -> void:
	var gs := _gs()
	if gs == null or not gs.has_method("write_checkpoint"):
		return
	var body := capture_state()
	if field_model != null and field_model.move_from != field_model.cell:
		body["position"] = [field_model.move_from.x, field_model.move_from.y]
	GameSave.apply_checkpoint_topup(boss_id, body)
	if body.get("party") is Array and not body.party.is_empty():
		party_hp = int(body.party[0].hp)
		_sync_party_save()
	var pos = body.get("position", [])
	var facing := String(body.get("facing", ""))
	body = capture_state()
	if pos is Array and pos.size() >= 2:
		body["position"] = pos
	if facing != "":
		body["facing"] = facing
	body.erase("_battle")
	body["screen"] = "field"
	gs.write_checkpoint(boss_id, body)

func open_shrine_save() -> void:
	_shrine_open = true
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.music_event("modal:save_prompt")
	# First visit: CH1_FIRST_SAVE_01. Later visits: SAVE_PROMPT_01 only (13:20 PT).
	if int(event_flags.get("ch1_first_save_seen", 0)) == 0:
		event_flags["ch1_first_save_seen"] = 1
		_play_beats(["ch1_first_save_1"])
	else:
		_play_keys(["SAVE_PROMPT_01"])

func _finish_shrine_save(choices: Dictionary) -> void:
	var picked := "YES"
	for k in choices:
		picked = String(choices[k])
	_shrine_open = false
	if picked != "YES":
		_enter_field(false, false)
		return
	var err := ERR_UNAVAILABLE
	var gs := _gs()
	# Flag is written when CH1_FIRST_QUIT_01 is dismissed, not before (QC-034 / 14:30).
	# A mid-SAVE_DONE_01 suspend keeps this in the text snap so the box still follows.
	_pending_first_quit = not _first_quit_shown and not _settings_first_quit_shown() and _is_mobile()
	if gs and gs.has_method("write_manual"):
		var body := capture_state()
		body["screen"] = "field"
		body.erase("_battle")
		err = gs.write_manual(gs.next_free_slot(), body)
	if err != OK:
		_pending_first_quit = false
		var ga := get_node_or_null("/root/GameAudio")
		if ga and audio_on and ga.has_method("play_sfx"):
			ga.play_sfx("SFX_ERROR")
		_shrine_followup = "fail"
		_play_keys(["SAVE_FAIL_01"])
		return
	var ga2 := get_node_or_null("/root/GameAudio")
	if ga2 and audio_on:
		ga2.music_event("modal:save_confirm")
	_shrine_followup = "done"
	_play_keys(["SAVE_DONE_01"])

## After SAVE_DONE_01 / SAVE_FAIL_01 / first-quit. "done" may still show the quit hint.
var _shrine_followup := ""

func _on_shrine_followup() -> void:
	var step := _shrine_followup
	_shrine_followup = ""
	if step == "done" and _maybe_first_quit_hint():
		_shrine_followup = "quit"
		return
	if step == "quit":
		_set_settings_first_quit_shown(true)
	_enter_field(false, false)

## First-quit hint (Pass 7 §7 / 13:20 PT): once, mobile only, after the first
## successful shrine save (after SAVE_DONE_01). Test hook: first_quit_hint_mobile.
var first_quit_hint_mobile := false
var _first_quit_shown := false
var _pending_first_quit := false

func _is_mobile() -> bool:
	return first_quit_hint_mobile or OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")

func _maybe_first_quit_hint() -> bool:
	if _first_quit_shown or not _is_mobile():
		return false
	if not _pending_first_quit and _settings_first_quit_shown():
		return false
	_pending_first_quit = false
	_first_quit_shown = true
	# Settings flag is written when this box is dismissed (QC-034 / 14:30).
	_play_keys(["CH1_FIRST_QUIT_01"])
	return true

const FIRST_QUIT_FLAG := "first_quit_shown"

func _settings_first_quit_shown() -> bool:
	var gs := _gs()
	if gs == null or gs.settings == null:
		return false
	return int(gs.settings.get_value(FIRST_QUIT_FLAG, 0)) != 0

func _set_settings_first_quit_shown(v: bool) -> void:
	var gs := _gs()
	if gs == null or gs.settings == null:
		return
	gs.settings.set_value(FIRST_QUIT_FLAG, 1 if v else 0)
	gs.settings.save()

func _raise_text() -> void:
	if text == null or world == null or text.get_parent() != world:
		return
	world.move_child(text, world.get_child_count() - 1)
	if text.view != null:
		text.view.z_index = 1

func _init_party() -> void:
	var lv := BattleModel.r("WARDEN_PARTY_LEVEL")
	party_level = lv
	party_xp = PartyStats.starting_xp()
	level_up_message = ""
	party_max_hp = PartyStats.stat("EDRIC", lv, "hp")
	party_hp = party_max_hp
	mp_charges = []
	var table := DataTables.table("res://data/magic/spell_power.csv")
	var sl := 1
	while table.has("SL%d" % sl):
		mp_charges.append(PartyStats.charges(lv, sl))
		sl += 1
	_sync_party_save()

## Pass 9 §1 starting purse (START_GELD) and bag (START_DRAUGHTS, 1 DRAUGHT, SG-17).
func _init_purse() -> void:
	geld = DataTables.int_of("res://data/stats/start.csv", "START_GELD")
	items = []
	# SG-17 / Pass 9 §1: start with 1 DRAUGHT in the one shared bag (bible 0678f6a9).
	var start_d := DataTables.int_of("res://data/stats/start.csv", "START_DRAUGHTS")
	if start_d > 0:
		items.append(["DRAUGHT", start_d])
	_sync_purse_save()

func item_count(id: String) -> int:
	for e in items:
		if String(e[0]) == id:
			return int(e[1])
	return 0

func set_item_count(id: String, n: int) -> void:
	n = maxi(0, n)
	for i in items.size():
		if String(items[i][0]) == id:
			if n == 0:
				items.remove_at(i)
			else:
				items[i][1] = n
			_sync_purse_save()
			return
	if n > 0:
		items.append([id, n])
	_sync_purse_save()

func _sync_purse_save() -> void:
	var gs := get_node_or_null("/root/GameSave")
	if gs == null:
		return
	if gs.live.is_empty():
		gs.live = SaveState.empty()
	gs.live["geld"] = geld
	gs.live["items"] = items.duplicate(true)

func _refill_party() -> void:
	party_hp = party_max_hp
	var lv := BattleModel.r("WARDEN_PARTY_LEVEL")
	for i in mp_charges.size():
		mp_charges[i] = PartyStats.charges(lv, i + 1)

func _start_naming() -> void:
	naming_model = NamingModel.new()
	naming_view = NamingView.new()
	naming_view.name = "Naming"
	naming_view.model = naming_model
	world.add_child(naming_view)
	_raise_text()
	_bind_naming_touch()
	_confirm_latch = true
	# Pass 7 §7 Ch 1 §1 / bible 455fb3cc: CH1_NAMING_01 shows before the grid.
	_naming_prompt = true
	_play_beats(["ch1_naming_1"])
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		ga.music_event("screen:naming")

func _load_field(map_id: String, arrival: Vector2i = Vector2i(-1, -1), facing: String = "") -> void:
	if field_view != null:
		field_view.queue_free()
		field_view = null
	field_model = FieldModel.new(FieldMap.load_map(map_id))
	field_model.flags = event_flags
	if arrival.x >= 0:
		field_model.cell = arrival
		if facing != "":
			field_model.facing = StringName(facing)
	field_view = FieldView.new()
	field_view.name = "Field"
	world.add_child(field_view)
	_raise_text()
	field_view.setup(field_model)
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.get("live") is Dictionary and not gs.live.is_empty():
		gs.live["map"] = map_id
		gs.live["position"] = [field_model.cell.x, field_model.cell.y]

func _gi() -> Node:
	return get_node_or_null("/root/GameInput")

func _set_state(s: StringName) -> void:
	state = s
	var gi := _gi()
	if gi:
		gi.context = "field_idle" if s == &"field" else ""
	if touch:
		var modes := {&"field": TouchLayer.Mode.FIELD, &"text": TouchLayer.Mode.TEXT, &"battle": TouchLayer.Mode.MENU, &"naming": TouchLayer.Mode.NAMING}
		if modes.has(s):
			touch.set_mode(modes[s])
	state_changed.emit(s)

func _music_location() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		var op: String = ga.enter_map(field_model.map.id, event_flags)
		if op == "none":
			ga.play_location(field_model.map.location, {})
		# QC-016 / L4420: after_battle return music applies only on the map the
		# battle started on. Entering Tamar always plays M16.
		if (last_result == BattleModel.Result.WIN and battle_model != null and ga.cue != null
				and field_model != null and field_model.map.id == _battle_map_id):
			var want := MusicDirector.after_battle(battle_model.formation, ga.cue.id)
			if want != ga.cue.id:
				var c := MusicCue.load_cue(want)
				ga.play_cue(want, c.state_for({}, field_model.map.location))

func _enter_field(resume_field_music := false, restart_music := true) -> void:
	_confirm_latch = true
	if field_view != null:
		field_view.visible = true
	_set_state(&"field")
	if resume_field_music:
		_resume_pre_fight_music()
	elif restart_music:
		_music_location()

func _resume_pre_fight_music() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga == null or not audio_on or _pre_fight_cue == "":
		return
	ga.resume_at(_pre_fight_cue, pre_fight_sample if pre_fight_sample >= 0 else 0, _pre_fight_state)
	resumed_sample = ga.last_entry_sample

func _physics_process(_d: float) -> void:
	if _soft_loss_phase != &"":
		_tick_soft_loss_fade()
		return
	if state == &"naming":
		_tick_naming()
		return
	if state == &"shop":
		_tick_shop()
		return
	if state == &"battle":
		if _is_fight1_soft_loss():
			# SG-10: play the losing round (messages + KO_01) before the fade.
			if text != null and text.is_modal():
				return
			if not _soft_loss_ready:
				return
			_tick_soft_loss_fade()
			return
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
				var ex: Dictionary = e.exit
				_load_field(String(ex.to), ex.get("arrival", Vector2i(-1, -1)), String(ex.get("facing", "")))
				_enter_field()
				_maybe_auto_scene()
				return

var _talk_npc := ""
## The CONFIRM that closes a box or ends a battle must not also act on the field (it would
## re-open the talk). Field CONFIRM waits until the button is released once.
var _confirm_latch := false

func _bind_naming_touch() -> void:
	var gi := _gi()
	if gi and gi.has_signal("pointer_image") and not gi.pointer_image.is_connected(_on_naming_image_tap):
		gi.pointer_image.connect(_on_naming_image_tap)
	if touch and touch.has_signal("naming_cmd") and not touch.naming_cmd.is_connected(_on_naming_cmd):
		touch.naming_cmd.connect(_on_naming_cmd)

func _unbind_naming_touch() -> void:
	var gi := _gi()
	if gi and gi.has_signal("pointer_image") and gi.pointer_image.is_connected(_on_naming_image_tap):
		gi.pointer_image.disconnect(_on_naming_image_tap)
	if touch and touch.has_signal("naming_cmd") and touch.naming_cmd.is_connected(_on_naming_cmd):
		touch.naming_cmd.disconnect(_on_naming_cmd)

func _sync_naming_column() -> void:
	if touch == null:
		return
	touch.naming_confirm = _naming_confirming
	if _naming_confirming:
		touch.set_mode(TouchLayer.Mode.NAMING)
		var hl := 0
		if text != null and text.model != null:
			hl = text.model.choice_cursor
		touch.set_items(PackedStringArray(["YES", "NO"]), hl)
	else:
		var hl := 4 if (naming_model != null and naming_model.on_end) else 0
		touch.set_items(PackedStringArray(["", "", "", "", NamingModel.CMD_END]), hl)

func _on_naming_cmd(cmd: StringName) -> void:
	if _naming_confirming:
		if text == null or text.model == null or not text.is_modal():
			return
		var act := {}
		match cmd:
			&"yes_focus":
				act = {"select": 0}
			&"no_focus":
				act = {"select": 1}
			&"yes":
				act = {"confirm": true} if text.model.choice_cursor == 0 else {"select": 0}
			&"no":
				act = {"cancel": true}
			_:
				return
		if not text.model.tick(act):
			_on_text_done(text.model.choices)
		else:
			_sync_naming_column()
		return
	if state != &"naming" or naming_model == null:
		return
	match cmd:
		&"end":
			naming_model.tap(NamingModel.CMD_END)
		&"back":
			naming_model.cancel()
		&"page1":
			naming_model.set_page(1)
		&"page2":
			naming_model.set_page(2)
	_sync_naming_column()
	if naming_model.done:
		_on_name_entered()

func _on_naming_image_tap(p: Vector2i) -> void:
	if state != &"naming" or naming_model == null or _naming_confirming:
		return
	var strip := NamingView.strip_at(p, OS.has_feature("mobile"))
	if strip == NamingModel.LABEL_ABC:
		naming_model.set_page(1)
	elif strip == NamingModel.LABEL_ABC_LOWER:
		naming_model.set_page(2)
	elif strip == NamingModel.CMD_END:
		naming_model.tap(NamingModel.CMD_END)
	else:
		naming_model.tap(NamingView.cell_at(p, naming_model.page_len()))
	_sync_naming_column()
	if naming_model.done:
		_on_name_entered()

func _tick_naming() -> void:
	var gi := _gi()
	if gi == null or naming_model == null:
		return
	if _confirm_latch:
		if not gi.held(&"confirm"):
			_confirm_latch = false
		return
	if gi.pressed(&"up"):
		naming_model.move(0, -1)
	elif gi.pressed(&"down"):
		naming_model.move(0, 1)
	elif gi.pressed(&"left"):
		naming_model.move(-1, 0)
	elif gi.pressed(&"right"):
		naming_model.move(1, 0)
	elif gi.pressed(&"cancel"):
		naming_model.cancel()
	elif gi.pressed(&"menu"):
		naming_model.jump_to_end()
	elif gi.pressed(&"page_l"):
		naming_model.set_page(1)
	elif gi.pressed(&"page_r"):
		naming_model.set_page(2)
	elif gi.pressed(&"confirm"):
		naming_model.confirm()
	_sync_naming_column()
	if naming_model.done:
		_on_name_entered()

func _on_name_entered() -> void:
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("set_hero_name"):
		gs.set_hero_name(naming_model.name)
	_naming_confirming = true
	# SG-13: only the YES/NO box here. The read-on row plays after YES, never after NO.
	_play_keys(["CH1_NAMING_02"])
	_sync_naming_column()

func _enter_road_after_naming() -> void:
	if naming_view != null:
		naming_view.queue_free()
		naming_view = null
	_unbind_naming_touch()
	_load_field(NEW_GAME_MAP)
	_enter_field()
	_maybe_auto_scene()

func _talk(npc: Dictionary) -> void:
	_talk_npc = String(npc.id)
	if String(npc.get("shop", "")) != "":
		open_shop(String(npc.shop))
		return
	var keys = npc.get("keys", [])
	if keys is Array and not keys.is_empty():
		_play_keys(keys)
	else:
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
	_pending_lose_cell = Vector2i(36, 8)
	_pending_set_flag = String(t.get("set_flag", ""))
	_pending_seen_flag = String(t.get("seen_flag", ""))
	var formation := String(t.get("formation", ""))
	var seen := _pending_seen_flag != "" and int(event_flags.get(_pending_seen_flag, 0)) != 0
	var beats: Array = t.get("repeat_beats", []) if seen else t.get("beats", [])
	if not beats.is_empty():
		if formation != "":
			_pending_formation = formation
		_play_beats(beats)
		return
	if t.kind == "shrine" or t.kind == "save":
		open_shrine_save()
		return
	if t.kind == "battle" or formation != "":
		_battle(formation)

func _on_battle_tutorial(payload: String) -> void:
	# payload is a comma-separated list of BattleTutorials kinds (fight, run, stone, draught, ko).
	if payload == "":
		return
	for kind in payload.split(",", false):
		if kind != "" and kind not in _tutorial_queue:
			_tutorial_queue.append(kind)
	if _battle_tutorial:
		return
	_play_next_tutorial()

func _play_next_tutorial() -> void:
	while not _tutorial_queue.is_empty():
		var kind := String(_tutorial_queue[0])
		_tutorial_queue.remove_at(0)
		if int(event_flags.get(BattleTutorials.flag_for(kind), 0)) != 0:
			continue
		_tutorial_kind = kind
		_battle_tutorial = true
		if battle_view != null:
			if battle_view.has_method("set_modal_lock"):
				battle_view.set_modal_lock(true)
			else:
				battle_view.commands_locked = true
		var keys: Array = BattleTutorials.keys_for(kind)
		if keys.is_empty():
			continue
		_play_keys(keys)
		return
	_finish_battle_tutorial()

func _play_keys(keys: Array) -> void:
	var want := {}
	for k in keys:
		want[String(k)] = true
	var rows := []
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		if want.has(String(r["key"])):
			rows.append(r)
	if rows.is_empty():
		return
	_set_state(&"text")
	var hero := "EDRIC"
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		hero = gs.hero_name()
	text.play(rows, hero)

func _finish_battle_tutorial() -> void:
	_battle_tutorial = false
	_tutorial_kind = ""
	if battle_view != null:
		if battle_view.has_method("set_modal_lock"):
			battle_view.set_modal_lock(false)
		else:
			battle_view.commands_locked = false
			battle_view.ignore_input_frames = 1
	_set_state(&"battle")

func _on_text_done(choices: Dictionary) -> void:
	if shop_model != null:
		_shop_text_done()
		return
	if _naming_prompt:
		_naming_prompt = false
		_confirm_latch = true
		_set_state(&"naming")
		_sync_naming_column()
		return
	if _soft_loss_ko:
		_soft_loss_ko = false
		event_flags[BattleTutorials.FLAG_KO] = 1
		_soft_loss_ready = true
		_set_state(&"battle")
		return
	if _battle_tutorial:
		var flag := BattleTutorials.flag_for(_tutorial_kind)
		if flag != "":
			event_flags[flag] = 1
		_play_next_tutorial()
		return
	if _naming_readon:
		_naming_readon = false
		_confirm_latch = true
		_enter_road_after_naming()
		return
	if _naming_confirming:
		_naming_confirming = false
		var picked := "YES"
		for k in choices:
			picked = String(choices[k])
		if picked != "YES":
			# SG-13 / QC-021: NO returns to the grid with no read-on box.
			naming_model.done = false
			naming_model.jump_to_end()
			_confirm_latch = true
			_set_state(&"naming")
			_sync_naming_column()
			return
		# YES: one read-on box (touch or press), then the road. TEXT mode so a
		# tap anywhere advances it; the YES/NO column is gone.
		_naming_readon = true
		if touch:
			touch.naming_confirm = false
		_play_keys(["CH1_NAMING_03", "CH1_NAMING_04"])
		return
	if _shrine_open:
		_finish_shrine_save(choices)
		return
	if _shrine_followup != "":
		_on_shrine_followup()
		return
	if _after_suspend_fail_map != "__none__":
		var mid := _after_suspend_fail_map
		_after_suspend_fail_map = "__none__"
		if mid == "":
			_start_naming()
		else:
			_load_field(mid)
			_enter_field()
			_maybe_auto_scene()
		return
	if _auto_flag != "":
		event_flags[_auto_flag] = 1
		_auto_flag = ""
	if _pending_seen_flag != "":
		event_flags[_pending_seen_flag] = 1
	# QC-017 / L4420: closing a box on the same map never restarts or hard-cuts the cue.
	_enter_field(false, false)
	talk_finished.emit(_talk_npc)
	if _pending_formation != "":
		var f := _pending_formation
		_pending_formation = ""
		_battle(f)

func _battle(formation: String) -> void:
	if not _skip_pre_boss_checkpoint and formation == "WARDEN_FIGHT":
		_write_pre_boss_checkpoint("WARDEN")
	last_result = BattleModel.Result.NONE
	_battle_map_id = field_model.map.id if field_model else ""
	_xp_awarded = false
	battle_model = BattleModel.new(formation, rng)
	battle_model.mp_charges = mp_charges
	battle_model.draughts = item_count("DRAUGHT")  # QC-026: shared bag, not DEV_START_DRAUGHTS
	if party_hp > 0:
		battle_model.party.hp = mini(party_hp, int(battle_model.party.max_hp))
	battle_view = BattleView.new()
	battle_view.name = "Battle"
	battle_view.touch = touch
	battle_view.tutorial_flags = event_flags
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		battle_view.hero = gs.hero_name()
	field_view.visible = false
	world.add_child(battle_view)
	_raise_text()
	_set_state(&"battle")
	battle_view.setup(battle_model)
	battle_view.finished.connect(_on_battle_done)
	if battle_view.has_signal("need_tutorial"):
		battle_view.need_tutorial.connect(_on_battle_tutorial)
	_end_fade_started = false
	_battle_fade_left = 0
	_jingle_pending = false
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on:
		_pre_fight_cue = ga.cue.id if ga.cue else ""
		_pre_fight_state = String(ga.state) if ga.cue else "Fresh"
		pre_fight_sample = ga.playback_sample()
		if pre_fight_sample < 0:
			pre_fight_sample = int(ga.last_entry_sample)
		ga.play_battle(formation)
	_soft_loss_done = false
	_soft_loss_ready = false
	_soft_loss_ko = false
	_soft_loss_phase = &""
	_soft_loss_left = 0
	_clear_screen_fade()
	_battle_tutorial = false
	_tutorial_queue = PackedStringArray()
	_tutorial_kind = ""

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

func _is_fight1_soft_loss() -> bool:
	# QC-013: use only this fight's result. Falling back to last_result made a
	# retry auto-lose while BattleModel.result was still NONE.
	if battle_model == null or String(battle_model.formation) != "ROAD_TUTORIAL":
		return false
	return battle_model.result == BattleModel.Result.LOSE

func _soft_loss_frames(id: String) -> int:
	return BattleModel.r(id)

func _ensure_screen_fade() -> Node2D:
	if _screen_fade != null and is_instance_valid(_screen_fade):
		return _screen_fade
	_screen_fade = SCREEN_FADE.new()
	_screen_fade.name = "ScreenFade"
	if world:
		world.add_child(_screen_fade)
	return _screen_fade

func _clear_screen_fade() -> void:
	if _screen_fade != null and is_instance_valid(_screen_fade):
		_screen_fade.queue_free()
	_screen_fade = null

func _tick_soft_loss_fade() -> void:
	if _soft_loss_done and _soft_loss_phase == &"":
		return
	jingle_cue = ""
	jingle_played = ""
	_jingle_pending = false
	if _soft_loss_phase == &"":
		_soft_loss_phase = &"fade_out"
		_soft_loss_left = _soft_loss_frames("SOFT_LOSS_FADE_OUT_FRAMES")
		_ensure_screen_fade()
		var ga := get_node_or_null("/root/GameAudio")
		if ga and audio_on:
			# Music fades over the same 30 frames (0.5 s), not the 250 ms placeholder.
			ga.fade_out(float(_soft_loss_left) / float(Engine.physics_ticks_per_second))
	match _soft_loss_phase:
		&"fade_out":
			_soft_loss_left -= 1
			_ensure_screen_fade().alpha = 1.0 - float(maxi(_soft_loss_left, 0)) / float(_soft_loss_frames("SOFT_LOSS_FADE_OUT_FRAMES"))
			if _soft_loss_left <= 0:
				_soft_loss_phase = &"black"
				_soft_loss_left = _soft_loss_frames("SOFT_LOSS_BLACK_FRAMES")
				_apply_soft_loss_reset()
		&"black":
			_soft_loss_left -= 1
			_ensure_screen_fade().alpha = 1.0
			if _soft_loss_left <= 0:
				_soft_loss_phase = &"fade_in"
				_soft_loss_left = _soft_loss_frames("SOFT_LOSS_FADE_IN_FRAMES")
				_resume_pre_fight_music()
		&"fade_in":
			_soft_loss_left -= 1
			_ensure_screen_fade().alpha = float(maxi(_soft_loss_left, 0)) / float(_soft_loss_frames("SOFT_LOSS_FADE_IN_FRAMES"))
			if _soft_loss_left <= 0:
				_finish_soft_loss()

func _apply_soft_loss_reset() -> void:
	# During the 15-frame black hold (SG-10 / L4420).
	if battle_view != null:
		if battle_view.finished.is_connected(_on_battle_done):
			battle_view.finished.disconnect(_on_battle_done)
		battle_view.queue_free()
		battle_view = null
	last_result = BattleModel.Result.NONE   # loss flag cleared
	_drop_road_tutorials()
	field_model.cell = Vector2i(36, 8)
	field_model.facing = &"right"
	field_model.moving = false
	_refill_party()
	_pending_set_flag = ""
	_pending_lose_cell = Vector2i.ZERO
	_confirm_latch = true
	if field_view != null:
		field_view.visible = true
	_set_state(&"field")

func _finish_soft_loss() -> void:
	if _soft_loss_done:
		_clear_screen_fade()
		_soft_loss_phase = &""
		return
	_soft_loss_done = true
	_soft_loss_phase = &""
	_soft_loss_ready = false
	_clear_screen_fade()
	battle_finished.emit(BattleModel.Result.LOSE)

func _drop_road_tutorials() -> void:
	if battle_model != null and String(battle_model.formation) == "ROAD_TUTORIAL":
		BattleTutorials.drop_unshown(event_flags)
	_copy_battle_party_back()

## QC-023 / bible §5 (L3849 suspend, L3873 party stats saved): the live party copy takes the
## battle HP before any save-body sync, so a suspend in that window stores the real HP.
func _copy_battle_party_back() -> void:
	if battle_model == null:
		return
	if party_hp >= 0:
		party_hp = int(battle_model.party.hp)
	# QC-026: using a DRAUGHT in battle writes the shared bag (persists after the fight).
	set_item_count("DRAUGHT", int(battle_model.draughts))

## Victory geld goes to the shared purse (QC-025, Pass 12 income / L4156). Capped at GELD_CAP.
func award_geld(n: int) -> void:
	var cap := DataTables.int_of("res://data/stats/rules.csv", "GELD_CAP")
	geld = clampi(geld + n, 0, cap)
	_sync_purse_save()

func award_xp(n: int) -> void:
	# Earned, shown (victory box) and stored. M1 does not level (SG-12 / L4423).
	party_xp += n
	level_up_message = ""
	if PartyStats.m1_level_up():
		var want := PartyStats.level_for_total(party_xp)
		if want > party_level:
			level_up_message = "Lv %d" % want
			party_level = want
			party_max_hp = PartyStats.stat("EDRIC", party_level, "hp")
	_sync_party_save()

func _sync_party_save() -> void:
	var loop := Engine.get_main_loop()
	if loop == null:
		return
	var gs: Node = loop.root.get_node_or_null("/root/GameSave")
	if gs == null:
		return
	if gs.live.is_empty():
		gs.live = SaveState.empty()
	gs.live["party"] = [{
		"id": "EDRIC",
		"level": party_level,
		"xp": party_xp,
		"hp": party_hp,
		"mp_charges": mp_charges.duplicate(),
	}]

func _on_battle_done(result: int) -> void:
	last_result = result
	if battle_model != null:
		battle_model.result = result
	if result == BattleModel.Result.WIN and battle_model != null and not _xp_awarded:
		_xp_awarded = true
		_copy_battle_party_back()   # QC-023: HP back before the XP sync writes the save body
		award_xp(battle_model.formation_xp())
		award_geld(battle_model.formation_geld())  # QC-025 / L4156
	if result == BattleModel.Result.LOSE and battle_model != null and String(battle_model.formation) == "ROAD_TUTORIAL":
		# Soft loss: no game-over screen, no M41. Messages are already shown
		# (finished fired after the action log). Play KO_01 if it is still due,
		# then the 30/15/30 fade in _tick_soft_loss_fade (SG-10 / L4420).
		jingle_cue = ""
		jingle_played = ""
		_jingle_pending = false
		_end_fade_started = true   # do not start the 250 ms win/loss fade
		if (battle_model.tutorial_first_ko
				and int(event_flags.get(BattleTutorials.FLAG_KO, 0)) == 0):
			_soft_loss_ko = true
			_play_keys(["CH1_TUTORIAL_KO_01"])
			return
		_soft_loss_ready = true
		return
	_drop_road_tutorials()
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
		battle_view.result_boxes = BattleText.victory_boxes_for(battle_model)
		battle_view.result_box = 0
		result_boxes_seen.append(battle_view.result_boxes[0])
		if touch:
			touch.set_mode(TouchLayer.Mode.TEXT)   # G-02: tap-anywhere is victory only
	else:
		var keys := _wipe_menu_keys()
		battle_view.result_menu = _wipe_menu_labels(keys)
		battle_view.result_menu_enabled = []
		for k in keys:
			battle_view.result_menu_enabled.append(_wipe_choice_enabled(k))
		battle_view.result_menu_visible = false
		battle_view.result_cursor = _wipe_menu_default_cursor(keys)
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
		if n <= 0:
			return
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
		var keys := _wipe_menu_keys()
		if keys.is_empty():
			return
		var idx := clampi(battle_view.result_cursor, 0, keys.size() - 1)
		var key := String(keys[idx])
		if not _wipe_choice_enabled(key):
			return  # 13:20 PT: LOAD SAVE is greyed and inert when there is no shrine save
		result_choice = key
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
	var choice := result_choice
	var formation := String(battle_model.formation) if battle_model != null else ""
	if battle_view != null:
		battle_view.queue_free()
		battle_view = null
	# QC-037: a finished fight must not stay in battle_model, or a later field
	# (or result-box) suspend reopens it and pays the rewards again.
	battle_model = null
	_result_formation = ""
	if result == BattleModel.Result.WIN and formation == "WARDEN_FIGHT":
		var gs := _gs()
		if gs and gs.has_method("on_boss_defeated"):
			gs.on_boss_defeated("WARDEN")
	if result == BattleModel.Result.WIN and _pending_set_flag != "":
		event_flags[_pending_set_flag] = 1
	_pending_set_flag = ""
	_pending_lose_cell = Vector2i.ZERO
	if result == BattleModel.Result.LOSE and choice == "SYS_WIPE_WAKE_AT_CHECKPOINT":
		_wake_at_checkpoint()
		battle_finished.emit(result)
		return
	if result == BattleModel.Result.LOSE and choice == "SYS_WIPE_LOAD_SAVE":
		_load_newest_shrine_save()
		battle_finished.emit(result)
		return
	if result == BattleModel.Result.LOSE and choice == "SYS_WIPE_RETURN_TO_TITLE":
		_return_to_title()
		battle_finished.emit(result)
		return
	_enter_field()
	battle_finished.emit(result)

## SG-21 (14:30): when WAKE and LOAD SAVE are both greyed, row 3 RETURN TO TITLE
## appears, live, and is highlighted by default.
const WIPE_WAKE := "SYS_WIPE_WAKE_AT_CHECKPOINT"
const WIPE_LOAD := "SYS_WIPE_LOAD_SAVE"
const WIPE_TITLE := "SYS_WIPE_RETURN_TO_TITLE"
const WIPE_STRINGS := "res://data/text/strings_en.csv"

func _wipe_menu_keys() -> PackedStringArray:
	var keys := PackedStringArray([WIPE_WAKE, WIPE_LOAD])
	if not _wipe_choice_enabled(WIPE_WAKE) and not _wipe_choice_enabled(WIPE_LOAD):
		keys.append(WIPE_TITLE)
	return keys

func _wipe_menu_labels(keys: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for k in keys:
		out.append(String(DataTables.row(WIPE_STRINGS, k).get("text", "")))
	return out

func _wipe_menu_default_cursor(keys: PackedStringArray) -> int:
	var i := keys.find(WIPE_TITLE)
	return i if i >= 0 else 0

## Boot back to naming (the current start screen). The bible names the row
## RETURN TO TITLE but does not define a title scene or whether files are kept;
## device saves stay on disk.
func _return_to_title() -> void:
	if field_view != null:
		field_view.queue_free()
		field_view = null
	field_model = null
	battle_model = null
	event_flags = {}
	var gs := _gs()
	if gs and gs.has_method("bind_event_flags"):
		gs.bind_event_flags(event_flags)
	_init_party()
	_init_purse()
	_start_naming()

func _wipe_choice_enabled(key: String) -> bool:
	var gs := _gs()
	if gs == null:
		return false
	if key == "SYS_WIPE_LOAD_SAVE":
		return gs.newest_manual_slot() != ""
	if key == "SYS_WIPE_WAKE_AT_CHECKPOINT":
		return gs.has_checkpoint()
	if key == "SYS_WIPE_RETURN_TO_TITLE":
		return true
	return true

## 13:20 PT: LOAD SAVE loads the newest shrine save by save_counter, no picker.
func _load_newest_shrine_save() -> void:
	var gs := _gs()
	if gs == null or not gs.has_method("newest_manual_slot"):
		_enter_field()
		return
	var id := String(gs.newest_manual_slot())
	if id == "":
		_enter_field()
		return
	var r: Dictionary = gs.load_manual(id)
	if not r.get("ok", false):
		_enter_field()
		return
	apply_state(r.data)

## Restore the pre-boss snapshot (not deleted on wake). The player is placed at the
## saved cell, which is the step before the trigger when we have move_from.
func _wake_at_checkpoint() -> void:
	var gs := _gs()
	if gs == null or not gs.has_method("load_checkpoint"):
		_enter_field()
		return
	var r: Dictionary = gs.load_checkpoint()
	if not r.get("ok", false):
		_enter_field()
		return
	apply_state(r.data)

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


# --- M1-13 shop -------------------------------------------------------------------------
## Talk -> intro box (CH1_STALL_01) -> buy list. Every box is modal (R4); CANCEL advances
## it like CONFIRM (ruling 12:08 (6)). Music is unchanged (no shop cue, 12:12 PT).
func open_shop(id: String) -> void:
	shop_model = ShopModel.new(id, geld, items, event_flags)
	if shop_model.stock_rows.is_empty():
		shop_model = null
		return
	shop_view = ShopView.new()
	shop_view.name = "Shop"
	shop_view.model = shop_model
	shop_view.visible = false
	world.add_child(shop_view)
	_raise_text()
	_bind_shop_touch()
	_shop_box("intro", "CH1_STALL_01")

func _shop_box(phase: String, key: String) -> void:
	shop_phase = StringName(phase)
	if shop_view != null:
		shop_view.visible = false
	_play_keys([key])
	if text.model != null:
		text.model.cancel_advances = true

func _shop_text_done() -> void:
	if shop_phase == &"farewell":
		_close_shop()
		return
	_shop_list()

func _shop_list() -> void:
	shop_phase = &"list"
	_shop_latch = true
	_shop_select = -1
	# QC-030 / SG-16: ignore input for N frames; a press must start after the box closed.
	_shop_lock_left = int(MenuFormat.rule("SHOP_INPUT_LOCK_FRAMES"))
	if shop_view != null:
		shop_view.visible = true
		# QC-029 / SG-15: in-frame GELD only when there is no touch bar.
		shop_view.show_frame_geld = (touch == null)
	_set_state(&"shop")
	if touch:
		touch.set_mode(TouchLayer.Mode.MENU)
		touch.set_items(shop_model.labels(), shop_model.cursor)
		if touch.has_method("set_geld"):
			touch.set_geld(geld)

func _close_shop() -> void:
	_unbind_shop_touch()
	if touch and touch.has_method("set_geld"):
		touch.set_geld(-1)
	if shop_view != null:
		shop_view.queue_free()
		shop_view = null
	shop_model = null
	shop_phase = &""
	_enter_field(false, false)
	talk_finished.emit(_talk_npc)

func _bind_shop_touch() -> void:
	var gi := _gi()
	if gi and not gi.pointer_select.is_connected(_on_shop_select):
		gi.pointer_select.connect(_on_shop_select)

func _unbind_shop_touch() -> void:
	var gi := _gi()
	if gi and gi.pointer_select.is_connected(_on_shop_select):
		gi.pointer_select.disconnect(_on_shop_select)

func _on_shop_select(i: int) -> void:
	if state == &"shop":
		_shop_select = i

## Q1 tap on a row: a non-highlighted selectable row moves the cursor, the highlighted row
## confirms. Empty rows 3-4 have no hit area.
func shop_input_locked() -> bool:
	return _shop_lock_left > 0 or (text != null and text.is_modal())

func shop_tap(i: int) -> void:
	if shop_input_locked():
		return
	if shop_model == null or not shop_model.selectable(i):
		if touch and shop_model != null:
			touch.column.set_highlight(shop_model.cursor)
		return
	if i == shop_model.cursor:
		shop_confirm(i)
	else:
		shop_model.cursor = i
		if touch:
			touch.column.set_highlight(i)

## CONFIRM on row i. Ignored while any box is up (double-buy guard, R4).
func shop_confirm(i: int) -> int:
	if shop_model == null or shop_phase != &"list" or shop_input_locked():
		return ShopModel.Result.NONE
	var res := shop_model.confirm(i)
	match res:
		ShopModel.Result.NONE:
			return res
		ShopModel.Result.LEAVE:
			shop_leave()
			return res
		ShopModel.Result.BOUGHT:
			geld = shop_model.geld
			items = shop_model.items
			_sync_purse_save()
			var ga := get_node_or_null("/root/GameAudio")
			if ga and ga.has_method("play_sfx"):
				ga.play_sfx("SFX_BUY")   # successful buy only (12:12 PT)
	# NO_GELD / FULL are silent: no sfx_error, no sfx_buy; the row stays enabled.
	_shop_box("reply", ShopModel.reply_key(res))
	return res

## LEAVE (row 5), footer BACK or CANCEL: farewell box, then the field.
func shop_leave() -> void:
	if shop_model == null or shop_phase != &"list" or shop_input_locked():
		return
	_shop_box("farewell", ShopModel.reply_key(ShopModel.Result.LEAVE))

func _tick_shop() -> void:
	# Decrement the post-box lock even when GameInput is missing (unit tests).
	if _shop_lock_left > 0:
		_shop_select = -1
		_shop_lock_left -= 1
		return
	if shop_model == null or text.is_modal():
		_shop_select = -1
		return
	var gi := _gi()
	if gi == null:
		return
	if _shop_latch:
		if not gi.held(&"confirm") and not gi.held(&"cancel"):
			_shop_latch = false
		_shop_select = -1
		return
	if _shop_select >= 0:
		var i := _shop_select
		_shop_select = -1
		shop_tap(i)
		return
	if gi.pressed(&"confirm"):
		shop_confirm(shop_model.cursor)
	elif gi.pressed(&"cancel"):
		shop_leave()
	elif gi.pressed(&"page_l") or gi.pressed(&"page_r"):
		var ga := get_node_or_null("/root/GameAudio")
		if ga and ga.has_method("play_sfx"):
			ga.play_sfx("SFX_ERROR")   # PAGE_L / PAGE_R greyed in M1 (one page)
	elif gi.pressed(&"down"):
		shop_model.move(1)
	elif gi.pressed(&"up"):
		shop_model.move(-1)
	if touch:
		touch.column.set_highlight(shop_model.cursor)
		if touch.has_method("set_geld"):
			touch.set_geld(geld)
