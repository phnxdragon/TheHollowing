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

## When true, start() skips the SG-26 boot order (used by --map=, force_map, and
## --boot-check) and just loads map_id, or names if map_id is empty.
var skip_boot_order := false

## Fade after "Go. Don't look back." is locked at 30 frames (0.5 s) out to black,
## then the night_road load (bible 12f9ee20 L4496).
const NIGHT_ROAD_FADE_FRAMES := 30
## SG-40 (bible 12f9ee20 L4497): every map load after a fade-out fades in over 30 f.
const MAP_FADE_IN_FRAMES := 30
var _story_fade_phase := &""     # out / hold / in
var _story_fade_left := 0
var _story_fade_map := ""
var _story_fade_arrival := Vector2i(-1, -1)
var _story_fade_facing := ""
var _story_fade_flag := ""
var _pending_shrine_save := false
var _whisper_gap_left := 0
var _data_error_open := false
var data_error_quit := false
## Test hook: do not call get_tree().quit() on SYS_DATA_ERROR_01.
var suppress_quit := false
## Test hook: FieldView treats the next load as a release build and checks this locked path.
var inject_locked_path := ""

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
	text.box_shown.connect(_on_box_shown)
	# M1-21a: shrine and checkpoint call capture_state directly. No suspend.
	_init_party()
	_init_purse()
	if map_id != "" or skip_boot_order:
		# --map= / force_map / --boot-check: do not consult shrine slots or suspend.
		if map_id == "":
			_start_naming()
		else:
			_load_field(map_id)
			_enter_field()
			_maybe_auto_scene()
		return
	_boot_m1()

## SG-26 (bible b36d70c9): M1 boot order for every cold boot and RETURN TO TITLE,
## until the M2 title screen exists. On M1-21a, step 1 is skipped entirely.
func _boot_m1() -> void:
	if _try_resume_suspend():
		return
	if _try_load_newest_shrine():
		return
	_start_naming()

## Step 1 is skipped entirely on M1-21a (SG-25 / SG-26 vs SG-25): do not read,
## resume, show SUSPEND_FAIL_01, or delete any suspend file. The file stays
## untouched (bytes and mtime) and boot falls through to step 2.
## M1-21b hook: a valid suspend resumes and returns true; a bad file shows
## SUSPEND_FAIL_01 and then falls through (return false), without deleting a
## future-format file. Do not call load_suspend here on M1-21a: that API
## deletes the file.
func _try_resume_suspend() -> bool:
	return false

## Step 2. Load the newest *valid* shrine slot (SG-19 / QC-042) at the shrine,
## with no picker and no box. newest_manual_slot already skips bad and v99 files.
func _try_load_newest_shrine() -> bool:
	var gs := _gs()
	if gs == null or not gs.has_method("newest_manual_slot"):
		return false
	var id := String(gs.newest_manual_slot())
	if id == "":
		return false
	var r: Dictionary = gs.load_manual(id)
	if not r.get("ok", false):
		return false
	apply_state(r.data)
	return true

func _gs() -> Node:
	return get_node_or_null("/root/GameSave")

func _starting_gear() -> Dictionary:
	var t := "res://data/stats/start.csv"
	return {
		"weapon": String(DataTables.row(t, "EDRIC_WEAPON").value),
		"armor": String(DataTables.row(t, "EDRIC_ARMOR").value),
		"helm": String(DataTables.row(t, "EDRIC_HELM").value),
	}

## Pass 11 §5 body for a shrine slot or checkpoint. Facing is stored as an extra
## key (the bible lists position and map, not facing).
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
	# QC-051 / SG-36: capture loaded/live gear exactly when present (including
	# {}). If a member or guest has no gear key, write {}. Never substitute
	# starting gear. _starting_gear() is only for new-game initialization.
	var pty: Array = []
	if gs and gs.live is Dictionary and gs.live.get("party") is Array:
		for m in gs.live.party:
			if m is Dictionary:
				pty.append((m as Dictionary).duplicate(true))
	if pty.is_empty():
		pty = [{
			"id": "EDRIC",
			"level": party_level,
			"xp": party_xp,
			"hp": party_hp,
			"mp_charges": mp_charges.duplicate(),
			"gear": _starting_gear(),
		}]
	else:
		var lead: Dictionary = pty[0]
		# QC-048: never rewrite a non-EDRIC lead's id. Session stats belong to
		# whoever is in slot 0. Do not touch gear here.
		var lead_id := String(lead.get("id", "EDRIC"))
		if lead_id == "":
			lead_id = "EDRIC"
		lead["id"] = lead_id
		lead["level"] = party_level
		lead["xp"] = party_xp
		lead["hp"] = party_hp
		lead["mp_charges"] = mp_charges.duplicate()
		pty[0] = lead
	d["party"] = pty
	# SG-29: always write the guest slot, in order after the party; {} when empty.
	var guest := {}
	if gs and gs.live is Dictionary and gs.live.get("guest") is Dictionary:
		guest = (gs.live.guest as Dictionary).duplicate(true)
	d["guest"] = guest
	SaveState.ensure_written_gear(d)
	d["screen"] = String(state)
	# SG-22 / SG-30: four uint32 parts, lossless through JSON. Never one JSON number.
	d["_rng"] = rng.export_parts()
	return d

## Restore a Pass 11 §5 shrine or checkpoint body onto the field.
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
	# QC-046: every load path (shrine, checkpoint, SG-26 boot) restores playtime.
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.frame = int(d.get("playtime_frames", 0))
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
		var lead_id := String(m.get("id", "EDRIC"))
		if lead_id == "":
			lead_id = "EDRIC"
		party_max_hp = PartyStats.stat(lead_id, party_level, "hp")
		party_hp = int(m.get("hp", party_max_hp))
		mp_charges = m.get("mp_charges", []).duplicate() if m.get("mp_charges") is Array else []
		if mp_charges.is_empty():
			_init_party()
			party_hp = int(m.get("hp", party_hp))
		# Re-copy the full party (and later the guest) so _sync_party_save
		# keeps members 2+ after writing Edric's live stats into [0].
		if gs:
			var kept: Array = []
			for mem in pty:
				if mem is Dictionary:
					kept.append((mem as Dictionary).duplicate(true))
			gs.live["party"] = kept
		_sync_party_save()
	if gs:
		var guest = d.get("guest", {})
		gs.live["guest"] = (guest as Dictionary).duplicate(true) if guest is Dictionary else {}
	# SG-30: parts (lossless) or a string; a legacy single number may be inexact.
	if d.has("_rng"):
		rng.import_saved(d.get("_rng"))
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

var _skip_pre_boss_checkpoint := false
var _shrine_open := false

## A-01 / SG-32: top up Edric on the live state first, then write the
## checkpoint from that live state so the file equals live. Other members
## and the guest are not touched. The GIRL / SYSTEM boxes are M1-29.
func _write_pre_boss_checkpoint(boss_id: String) -> void:
	var gs := _gs()
	if gs == null or not gs.has_method("write_checkpoint"):
		return
	var body := capture_state()
	if field_model != null and field_model.move_from != field_model.cell:
		body["position"] = [field_model.move_from.x, field_model.move_from.y]
	GameSave.apply_checkpoint_topup(boss_id, body)
	if gs and body.get("party") is Array:
		var topped: Array = []
		for mem in body.party:
			if mem is Dictionary:
				topped.append((mem as Dictionary).duplicate(true))
		gs.live["party"] = topped
		if not topped.is_empty() and String(topped[0].get("id", "")) == "EDRIC":
			party_hp = int(topped[0].hp)
		_sync_party_save()
	var pos = body.get("position", [])
	var facing := String(body.get("facing", ""))
	body = capture_state()
	if pos is Array and pos.size() >= 2:
		body["position"] = pos
	if facing != "":
		body["facing"] = facing
	if boss_id == "WARDEN":
		# bible 9c8512f8: a retry after WAKE spawns at [8,11] facing up.
		body["position"] = [8, 11]
		body["facing"] = "up"
	body.erase("_battle")
	body["screen"] = "field"
	gs.write_checkpoint(boss_id, body)

const HEAL_RULES := "res://data/maps/heal_rules.csv"
const WELL_FIRST_FLAG := "ch1_well_drunk"
const WARDEN_PRE_02_FLAG := "ch1_warden_pre_02_seen"
const WARDEN_DOWN_FLAG := "ch1_warden_down"
const WARDEN_WON_FLAG := "ch1_warden_won"
const DUSK_SCENE_FLAG := "ch1_dusk_scene_a_seen"

func _heal_rule(id: String) -> int:
	return DataTables.int_of(HEAL_RULES, id, "value")

func _chapter() -> int:
	var gs := _gs()
	var c := int(gs.live.get("chapter", 0)) if gs and gs.live is Dictionary else 0
	return c if c > 0 else 1

func _lead_id() -> String:
	var gs := _gs()
	if gs and gs.live is Dictionary and gs.live.get("party") is Array and not gs.live.party.is_empty() and gs.live.party[0] is Dictionary:
		return String(gs.live.party[0].get("id", "EDRIC"))
	return "EDRIC"

func _refill_charges(into: Array, lv: int) -> Array:
	var out: Array = into.duplicate()
	for i in out.size():
		out[i] = PartyStats.charges(lv, i + 1)
	return out

## Pass 7 §7 / A-01: the Tamar well fully restores Edric's HP and spell charges
## by day in Ch 1 (the whole party is Edric alone). Guest and other members
## are not healed. Gone at dusk. Status is not cured; cost is 0.
func open_well() -> void:
	if _heal_rule("WELL_HEAL_DAY_ONLY") != 0 and int(event_flags.get("ch1_dusk", 0)) != 0:
		return
	if _chapter() > _heal_rule("WELL_HEAL_CHAPTER"):
		return
	var gs := _gs()
	if gs and gs.live.get("party") is Array:
		for m in gs.live.party:
			if not (m is Dictionary) or String(m.get("id", "")) != "EDRIC":
				continue
			if _heal_rule("WELL_HEAL_HP_FULL") != 0:
				m.hp = PartyStats.max_hp(m)
			if _heal_rule("WELL_HEAL_CHARGES_FULL") != 0 and m.get("mp_charges") is Array:
				m.mp_charges = _refill_charges(m.mp_charges, int(m.get("level", party_level)))
	if _lead_id() == "EDRIC":
		if _heal_rule("WELL_HEAL_HP_FULL") != 0:
			party_hp = party_max_hp
		if _heal_rule("WELL_HEAL_CHARGES_FULL") != 0:
			var lv := party_level if party_level > 0 else BattleModel.r("WARDEN_PARTY_LEVEL")
			mp_charges = _refill_charges(mp_charges, lv)
	_sync_party_save()
	# WELL_HEAL_CURES_STATUS and WELL_HEAL_COST are data-driven and currently 0.
	if int(event_flags.get(WELL_FIRST_FLAG, 0)) == 0:
		event_flags[WELL_FIRST_FLAG] = 1
		_play_keys(["CH1_WELL_01", "CH1_WELL_02"])
	else:
		_play_keys(["CH1_WELL_02"])

## Walk-up at dusk: GIRL (only if Edric is below the floor; HP rises as it closes),
## then the checkpoint write from live (SG-32), SYSTEM once per game, PRECENTOR,
## then the fight.
var _warden_pre := ""
var _warden_after := ""

func _start_warden_sequence() -> void:
	_warden_pre = "girl"
	_advance_warden_pre()

func _advance_warden_pre() -> void:
	if _warden_pre == "girl":
		if GameSave.checkpoint_topup_needed("WARDEN", capture_state()):
			_warden_pre = "after_girl"
			_play_keys(["CH1_WARDEN_PRE_01"])
			return
		_warden_pre = "write"
	if _warden_pre == "after_girl":
		# SG-32: apply the Edric-only top-up to live, then write from live.
		_warden_pre = "write"
	if _warden_pre == "write":
		# QC-052 / bible 68b1a620: SYSTEM is once per save history. Set the
		# flag on live before the checkpoint is written from live, so WAKE
		# never replays CH1_WARDEN_PRE_02. Show SYSTEM on this visit only
		# if the flag was not already set (first walk-up).
		var first_system := int(event_flags.get(WARDEN_PRE_02_FLAG, 0)) == 0
		event_flags[WARDEN_PRE_02_FLAG] = 1
		_write_pre_boss_checkpoint("WARDEN")
		if first_system:
			_warden_pre = "system"
			_play_keys(["CH1_WARDEN_PRE_02"])
			return
		_warden_pre = "precentor"
	if _warden_pre == "system":
		_warden_pre = "precentor"
	if _warden_pre == "precentor":
		_warden_pre = "battle"
		_play_keys(["CH1_WARDEN_PRE_03"])
		return
	if _warden_pre == "battle":
		_warden_pre = ""
		_skip_pre_boss_checkpoint = true
		_battle("WARDEN_FIGHT")
		_skip_pre_boss_checkpoint = false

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
	if inject_locked_path != "":
		field_view.treat_as_release = true
		field_view.inject_locked_path = inject_locked_path
	field_view.setup(field_model)
	if field_view.data_error != "" and field_view.is_release_build():
		field_view.visible = false
		_data_error_open = true
		_play_keys(["SYS_DATA_ERROR_01"])
		return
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
		# "silence" (Tamar dusk): do not start M16.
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
	if _whisper_gap_left > 0:
		_whisper_gap_left -= 1
	if _story_fade_phase != &"":
		_tick_story_fade()
		return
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
			"well":
				open_well()
				return
			"shrine":
				if int(event_flags.get("ch1_shrine_scene_a_done", 0)) != 0:
					open_shrine_save()
				return
			"trigger":
				_on_trigger(e.trigger)
				return
			"step":
				_maybe_whisper(e.cell)
			"exit":
				var ex: Dictionary = e.exit
				var dest := String(ex.to)
				var table: Dictionary = DataTables.table("res://data/maps/field_maps.csv")
				if not table.has(dest):
					# PLACEHOLDER: loc 9 / chapter_end is not a field map in M1-35.
					return
				_load_field(dest, ex.get("arrival", Vector2i(-1, -1)), String(ex.get("facing", "")))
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
	var need := String(a.get("need_flag", ""))
	if need != "" and int(event_flags.get(need, 0)) == 0:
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
		if String(t.get("kind", "")) == "scene_shrine" or String(t.get("id", "")) == "SHRINE_SCENE_A":
			_pending_shrine_save = true
			if field_model != null:
				field_model.facing = &"up"
			var ga := get_node_or_null("/root/GameAudio")
			if ga and audio_on:
				ga.music_event("scene_header:ch1_shrine_scene_a")
		_play_beats(beats)
		return
	if t.kind == "shrine" or t.kind == "save":
		open_shrine_save()
		return
	if formation == "WARDEN_FIGHT":
		_start_warden_sequence()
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

## SG-41: TAMAR TOKEN enters live state when CH1_SCENE_A_SHRINE_09 shows, before the first shrine write.
func _on_box_shown(key: String) -> void:
	if key == "CH1_SCENE_A_SHRINE_09":
		_grant_tamar_token()

func _grant_tamar_token() -> void:
	var gs := _gs()
	if gs == null:
		return
	if gs.live.is_empty():
		gs.live = SaveState.empty()
	var tokens = gs.live.get("tokens", [])
	if not (tokens is Array):
		tokens = []
	for e in tokens:
		if e is Dictionary and SaveState.is_tamar_token(e):
			return
	tokens.append(SaveState.tamar_token_entry())
	gs.live["tokens"] = tokens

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
	if _data_error_open:
		_data_error_open = false
		data_error_quit = true
		if not suppress_quit:
			get_tree().quit()
		return
	if _shrine_open:
		_finish_shrine_save(choices)
		return
	if _shrine_followup != "":
		_on_shrine_followup()
		return
	if _warden_pre != "":
		_advance_warden_pre()
		return
	if _warden_after != "":
		_advance_warden_after()
		return
	if _auto_flag != "":
		event_flags[_auto_flag] = 1
		_auto_flag = ""
	if _pending_seen_flag != "":
		event_flags[_pending_seen_flag] = 1
	# Non-battle triggers write set_flag when the boxes close (shrine scene A).
	if _pending_set_flag != "" and _pending_formation == "":
		event_flags[_pending_set_flag] = 1
		_pending_set_flag = ""
	if _pending_shrine_save:
		_pending_shrine_save = false
		open_shrine_save()
		return
	# PLACEHOLDER until M1-14: finishing the Precentor's cistern-job box
	# fades out 30f and loads Tamar at dusk with ch1_dusk set, then fades in 30f
	# (bible e18f9603 L4499 / L1291 / SG-40). Story bridge, not a dev trigger.
	if String(_talk_npc) == "PRECENTOR" and int(event_flags.get("ch1_dusk", 0)) == 0:
		_enter_tamar_dusk()
		talk_finished.emit(_talk_npc)
		return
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
	var rest: Array = []
	var head := {}
	if gs.live.get("party") is Array and not gs.live.party.is_empty() and gs.live.party[0] is Dictionary:
		head = (gs.live.party[0] as Dictionary).duplicate(true)
		for i in range(1, gs.live.party.size()):
			rest.append(gs.live.party[i])
	else:
		# New-game initialization only: starting gear belongs here, not in capture_state.
		head["gear"] = _starting_gear()
	var lead_id := String(head.get("id", "EDRIC"))
	if lead_id == "":
		lead_id = "EDRIC"
	# QC-048: keep the loaded lead id (and any other keys). Only the live
	# session fields are refreshed.
	head["id"] = lead_id
	head["level"] = party_level
	head["xp"] = party_xp
	head["hp"] = party_hp
	head["mp_charges"] = mp_charges.duplicate()
	var pty: Array = [head]
	pty.append_array(rest)
	for m in pty:
		if m is Dictionary:
			SaveState.ensure_member_gear(m)
	gs.live["party"] = pty
	if gs.live.get("guest") is Dictionary and String(gs.live.guest.get("id", "")) != "":
		SaveState.ensure_member_gear(gs.live.guest)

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
		if not _confirm_wipe_at_cursor():
			return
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
	# QC-037: a finished fight must not stay in battle_model, or a later
	# field capture would still see it as live.
	battle_model = null
	if result == BattleModel.Result.WIN and formation == "WARDEN_FIGHT":
		# bible e81d8192: set ch1_warden_won on live, then CC-03 clears the
		# Warden checkpoint. L4492 does not amend CC-03. Do not write a
		# post-fight checkpoint. A loss does not set the flag. The flag
		# reaches disk through normal saves (field-idle suspend, shrine).
		event_flags[WARDEN_WON_FLAG] = 1
		_pending_set_flag = ""
		var gs := _gs()
		if gs and gs.has_method("on_boss_defeated"):
			gs.on_boss_defeated("WARDEN")
	elif result == BattleModel.Result.WIN and _pending_set_flag != "":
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
	if result == BattleModel.Result.WIN and formation == "WARDEN_FIGHT":
		_start_warden_after()
	battle_finished.emit(result)

## SG-21 / SG-39 (bible 12f9ee20 L4497): row 3 RETURN TO TITLE appears when WAKE
## and LOAD SAVE are both greyed. The cursor opens on the first live row.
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
	var enabled: Array = []
	for k in keys:
		enabled.append(_wipe_choice_enabled(k))
	return MenuFormat.first_live_row(enabled)

## SG-27: in test mode (GameRng.fixed_seed / --seed=) the fixed seed carries
## into the run started by RETURN TO TITLE. Outside test mode the seed is fresh.
func _reseed_for_new_run() -> void:
	var gr := get_node_or_null("/root/GameRng")
	if gr and bool(gr.fixed_seed):
		gr.new_run(int(gr.seed_value))
		rng.seed_with(int(gr.seed_value), 0x46_50)
		return
	var new_seed := int(Time.get_unix_time_from_system()) ^ Time.get_ticks_usec()
	if gr:
		if new_seed == int(gr.seed_value):
			new_seed += 1
		gr.new_run(new_seed)
		rng.seed_with(int(gr.seed_value), 0x46_50)
	else:
		rng.seed_with(new_seed, 0x46_50)

## SG-23 / SG-24 / SG-26: a completely fresh session, then the same boot
## order as a cold boot. Disk files are not written or deleted. Under SG-21,
## row 3 only appears when there is no valid slot, so this still ends at
## naming in practice.
func _return_to_title() -> void:
	if field_view != null:
		field_view.queue_free()
		field_view = null
	field_model = null
	battle_model = null
	if naming_view != null and is_instance_valid(naming_view):
		naming_view.queue_free()
	naming_view = null
	naming_model = null
	last_result = -1
	_xp_awarded = false
	result_choice = ""
	result_boxes_seen = []
	_pending_formation = ""
	_pending_set_flag = ""
	_pending_lose_cell = Vector2i.ZERO
	_pending_seen_flag = ""
	_auto_flag = ""
	_shrine_open = false
	_skip_pre_boss_checkpoint = false
	_soft_loss_done = false
	_soft_loss_ready = false
	_soft_loss_ko = false
	_soft_loss_phase = &""
	_battle_tutorial = false
	_tutorial_queue = PackedStringArray()
	_naming_confirming = false
	_naming_prompt = false
	_naming_readon = false
	event_flags = {}
	var gs := _gs()
	if gs:
		gs.live = SaveState.empty()
		if gs.has_method("bind_event_flags"):
			gs.bind_event_flags(event_flags)
	_init_party()
	_init_purse()
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.frame = 0
	_reseed_for_new_run()
	# SG-26: after the fresh session, run the same boot order as a cold boot.
	_boot_m1()

## Returns false if the highlighted row is greyed (sfx only) or the menu is empty.
func _confirm_wipe_at_cursor() -> bool:
	var keys := _wipe_menu_keys()
	if keys.is_empty() or battle_view == null:
		return false
	var idx := clampi(battle_view.result_cursor, 0, keys.size() - 1)
	var key := String(keys[idx])
	if not _wipe_choice_enabled(key):
		# SG-39: greyed rows can be selected; confirm plays sfx_error and does nothing.
		_play_menu_error_sfx()
		return false
	result_choice = key
	return true

func _play_menu_error_sfx() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("play_sfx"):
		ga.play_sfx("SFX_ERROR")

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

## PLACEHOLDER until M1-14: the climb-out after the cistern last room sets ch1_dusk.
## Until then, finishing the Precentor's cistern-job box uses the same 30f fade-out
## / 30f fade-in as "Go. Don't look back." (bible e18f9603 L4499, L1291, SG-40).
## Spawn [7,12] facing up. ch1_dusk is set when the dusk map loads, at black.
## No music until M31.
func _enter_tamar_dusk() -> void:
	_talk_npc = ""
	_start_story_fade("TAMAR_DEV", Vector2i(7, 12), "up", "ch1_dusk")

## After the Warden falls: CH1_WARDEN_AFTER_01, then Orrin appears at [12,9]
## facing left (stand-only, no walk-in) for CH1_SCENE_A_AFTER_01 / 02.
func _start_warden_after() -> void:
	_warden_after = "hymn"
	_play_keys(["CH1_WARDEN_AFTER_01"])

func _advance_warden_after() -> void:
	if _warden_after == "hymn":
		# Appear for the ORRIN line; no walk cycle (bible 9c8512f8 / 00:15).
		event_flags[WARDEN_DOWN_FLAG] = 1
		if field_view != null:
			field_view._update()
		_warden_after = "orrin"
		_play_keys(["CH1_SCENE_A_AFTER_01"])
		return
	if _warden_after == "orrin":
		_warden_after = "hero"
		_play_keys(["CH1_SCENE_A_AFTER_02"])
		return
	_warden_after = ""
	_try_enter_night_road()

## "Go. Don't look back." fades out 30 frames to black, then loads night_road [3,8]
## facing west (bible 12f9ee20 L4496; SL 00:12). The arrival fade-in is 30 f (SG-40, L4497).
## The cistern-job dusk bridge reuses this same fade (bible e18f9603 L4499).
func _try_enter_night_road() -> void:
	var table: Dictionary = DataTables.table("res://data/maps/field_maps.csv")
	if not table.has("night_road"):
		_enter_field(false, false)
		return
	_start_story_fade("night_road", Vector2i(3, 8), "left")

func _start_story_fade(map_id: String, arrival: Vector2i, facing: String, flag: String = "") -> void:
	_story_fade_map = map_id
	_story_fade_arrival = arrival
	_story_fade_facing = facing
	_story_fade_flag = flag
	_story_fade_phase = &"out"
	_story_fade_left = NIGHT_ROAD_FADE_FRAMES
	_set_state(&"fade")
	_ensure_screen_fade()
	_align_screen_fade()
	_ensure_screen_fade().alpha = 0.0

func _align_screen_fade() -> void:
	if _screen_fade == null or not is_instance_valid(_screen_fade):
		return
	# Keep the 256x224 fade rect on the visible screen while the field scrolls.
	if field_view != null and is_instance_valid(field_view):
		_screen_fade.position = Vector2(-field_view.position.x, -field_view.position.y)
	else:
		_screen_fade.position = Vector2.ZERO

func _tick_story_fade() -> void:
	_align_screen_fade()
	if _story_fade_phase == &"out":
		_story_fade_left -= 1
		_ensure_screen_fade().alpha = 1.0 - float(maxi(_story_fade_left, 0)) / float(NIGHT_ROAD_FADE_FRAMES)
		if _story_fade_left > 0:
			return
		# Load the destination only once the screen is black (QC-055 / SG-40).
		if _story_fade_flag != "":
			event_flags[_story_fade_flag] = 1
		_load_field(_story_fade_map, _story_fade_arrival, _story_fade_facing)
		if _data_error_open:
			_story_fade_phase = &""
			_clear_screen_fade()
			return
		_enter_field()
		_story_fade_phase = &"in"
		_story_fade_left = MAP_FADE_IN_FRAMES
		_ensure_screen_fade().alpha = 1.0
		return
	if _story_fade_phase == &"in":
		_story_fade_left -= 1
		_ensure_screen_fade().alpha = float(maxi(_story_fade_left, 0)) / float(MAP_FADE_IN_FRAMES)
		if _story_fade_left > 0:
			return
		_story_fade_phase = &""
		_clear_screen_fade()
		_maybe_auto_scene()
		return
	_story_fade_phase = &""

func _maybe_whisper(cell: Vector2i) -> void:
	if field_model == null or field_model.map == null:
		return
	if not field_model.map.is_mist_core(cell):
		return
	if _whisper_gap_left > 0:
		return
	var den := DataTables.int_of("res://data/text/text_rules.csv", "WHISPER_STEP_DEN")
	if den <= 0 or rng.next_below(den) != 0:
		return
	var rows: Array = []
	for r in CsvTable.load_file("res://data/text/whispers_en.csv").rows:
		if String(r.get("region", "")) == "KESH":
			rows.append(r)
	if rows.is_empty():
		return
	var pick: Dictionary = rows[rng.next_below(rows.size())]
	_whisper_gap_left = DataTables.int_of("res://data/text/text_rules.csv", "WHISPER_MIN_GAP_FRAMES")
	_play_whisper(pick)

func _play_whisper(row: Dictionary) -> void:
	var rec := {
		"key": String(row.get("key", "")),
		"scene": "",
		"beat": "",
		"speaker": "",
		"portrait": "0",
		"border": "broken",
		"input": "any",
		"mode": "auto",
		"speed": "default",
		"text": String(row.get("text", "")),
	}
	_set_state(&"text")
	var hero := "EDRIC"
	var gs := get_node_or_null("/root/GameSave")
	if gs and gs.has_method("hero_name"):
		hero = gs.hero_name()
	text.play([rec], hero)
	var ga := get_node_or_null("/root/GameAudio")
	if ga and audio_on and ga.has_method("whisper_shown"):
		ga.whisper_shown()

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
