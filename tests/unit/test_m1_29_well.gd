extends TestCase
## M1-29: Tamar well heal (day only), dusk-gated Warden approach, pre-boss boxes,
## and a Warden soft-lock check (Pass 7 §7 / A-01 / QC-052, bible 68b1a620).
## Checkpoint writes follow SG-29 (full party + guest), SG-32 (Edric-only
## top-up on live, then write), and SG-36 (gear key always written).

const ROOT := "user://test_tmp/m1_29_well"
const HEAL := "res://data/maps/heal_rules.csv"
const STARTING_GEAR := {"weapon": "IRONSWD", "armor": "LEATHER", "helm": "HOOD"}

func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameSave")

func _install() -> void:
	_rm(ROOT)
	var gs := _gs()
	gs.backend = LocalSaveBackend.new(ROOT + "/saves", ROOT + "/local")
	gs.settings = SettingsStore.new(ROOT + "/local/settings.json").load_or_default()
	gs.state_provider = Callable()
	gs.live = {}

func _restore() -> void:
	var gs := _gs()
	gs.backend = LocalSaveBackend.new()
	gs.settings = SettingsStore.shared()
	gs.state_provider = Callable()
	gs.live = {}
	_rm(ROOT)

func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(d))
	DirAccess.remove_absolute(dir)

func _session(map_id: String = "TAMAR_DEV") -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, map_id)
	return [world, s]

func _free(pair: Array) -> void:
	for n in [pair[1], pair[0]]:
		if n != null and is_instance_valid(n):
			n.free()

func _key(s: PlaySession) -> String:
	if s.text == null or s.text.model == null:
		return ""
	return String(s.text.model.current().get("key", ""))

func _advance_box(s: PlaySession) -> void:
	if s.text == null or s.text.model == null or s.state != &"text":
		return
	if s.text.model.index < s.text.model.rows.size() - 1:
		s.text.model.shown = s.text.model.full_text().length()
		s.text.model.phase = TextBoxModel.Phase.WAIT
		s.text.model._next()
		if s.text.model.phase == TextBoxModel.Phase.DONE:
			s._on_text_done(s.text.model.choices if s.text.model.choices else {})
		return
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done(s.text.model.choices if s.text.model.choices else {})

func _close_box(s: PlaySession) -> void:
	_advance_box(s)

func _advance_all_text(s: PlaySession, cap: int = 8) -> void:
	var n := 0
	while s.state == &"text" and n < cap:
		_close_box(s)
		n += 1

func _face_well(s: PlaySession) -> void:
	s.field_model.cell = Vector2i(9, 10)
	s.field_model.facing = &"up"
	s.field_model.moving = false

func _assert_gear_keys(body: Dictionary, why: String) -> void:
	for i in body.get("party", []).size() if body.get("party") is Array else 0:
		var m = body.party[i]
		check(m is Dictionary and (m as Dictionary).has("gear"), "%s: party[%d] missing gear key" % [why, i])
	var g = body.get("guest", {})
	if g is Dictionary and String(g.get("id", "")) != "":
		check(g.has("gear"), "%s: guest missing gear key" % why)

func _set_live_party(s: PlaySession, members: Array, guest: Dictionary = {}) -> void:
	var gs := _gs()
	var pty: Array = []
	for m in members:
		pty.append((m as Dictionary).duplicate(true))
	gs.live["party"] = pty
	gs.live["guest"] = guest.duplicate(true)
	var lead: Dictionary = pty[0]
	s.party_level = int(lead.get("level", s.party_level))
	s.party_xp = int(lead.get("xp", s.party_xp))
	s.party_hp = int(lead.get("hp", s.party_hp))
	s.party_max_hp = PartyStats.stat(String(lead.id), s.party_level, "hp")
	if lead.get("mp_charges") is Array:
		s.mp_charges = lead.mp_charges.duplicate()

func _ids_hp(pty) -> Array:
	var out: Array = []
	if pty is Array:
		for m in pty:
			if m is Dictionary:
				out.append([String(m.get("id", "")), int(m.get("hp", -1))])
	return out


func test_well_heals_by_day_and_is_gone_at_dusk() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	eq(DataTables.int_of(HEAL, "WELL_HEAL_DAY_ONLY", "value"), 1)
	eq(DataTables.int_of(HEAL, "WELL_HEAL_HP_FULL", "value"), 1)
	eq(DataTables.int_of(HEAL, "WELL_HEAL_CHARGES_FULL", "value"), 1)
	eq(DataTables.int_of(HEAL, "WELL_HEAL_CURES_STATUS", "value"), 0)
	eq(DataTables.int_of(HEAL, "WELL_HEAL_COST", "value"), 0)
	s.party_hp = 10
	s.mp_charges = [0, 0, 0, 0, 0, 0]
	s.geld = 40
	_face_well(s)
	check(s.field_model.map.is_well(s.field_model.facing_cell()), "facing the well from [9,10]")
	var ev: Array = s.field_model.tick({"confirm": true})
	eq(ev[0].type, "well")
	s.open_well()
	eq(s.party_hp, s.party_max_hp)
	eq(s.mp_charges[0], PartyStats.charges(s.party_level, 1), "charges refilled")
	eq(s.geld, 40, "the well is free")
	eq(_key(s), "CH1_WELL_01")
	eq(s.text.model.full_text(), "EDRIC drinks. Cold,\nsweet, four hundred\nyears deep.")
	_close_box(s)
	eq(_key(s), "CH1_WELL_02")
	eq(s.text.model.full_text(), "HP and charges restored.\nThe well asks nothing.")
	_close_box(s)
	eq(s.state, &"field")
	# Later drinks: second box only.
	s.party_hp = 12
	s.open_well()
	eq(s.party_hp, s.party_max_hp)
	eq(_key(s), "CH1_WELL_02")
	_close_box(s)
	# By day the Warden trigger is inert.
	check(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags).is_empty())
	# At dusk the heal is gone and walking to the well starts the Warden sequence.
	s.event_flags["ch1_dusk"] = 1
	s.party_hp = 15
	s.open_well()
	eq(s.party_hp, 15, "no heal at dusk")
	eq(s.state, &"field")
	var dusk_t: Dictionary = s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags)
	eq(String(dusk_t.formation), "WARDEN_FIGHT")
	_free(pair)
	_restore()


func test_warden_pre_boxes_and_checkpoint_write() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.party_hp = 20
	s.set_item_count("DRAUGHT", 0)
	_face_well(s)
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))
	eq(_key(s), "CH1_WARDEN_PRE_01", "GIRL box only when HP is below the floor")
	eq(s.party_hp, 20, "HP rises as the GIRL box closes, not before")
	check(not _gs().has_checkpoint(), "checkpoint is written after the GIRL box")
	_close_box(s)
	var floor_hp := PartyStats.hp_floor(s.party_max_hp, 60)
	eq(s.party_hp, floor_hp)
	check(_gs().has_checkpoint())
	var ck: Dictionary = _gs().load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	eq(int(ck.data.party[0].hp), floor_hp, "file equals live after SG-32 top-up")
	_assert_gear_keys(ck.data, "warden checkpoint")
	check(int(ck.data.event_flags.get(PlaySession.WARDEN_PRE_02_FLAG, 0)) == 1, "SYSTEM-seen flag is in the checkpoint (QC-052)")
	eq(_key(s), "CH1_WARDEN_PRE_02")
	eq(s.text.model.full_text(), "A cold stillness. Fall,\nand you wake here.")
	_close_box(s)
	eq(_key(s), "CH1_WARDEN_PRE_03")
	_close_box(s)
	eq(s.state, &"battle")
	eq(s.battle_model.formation, "WARDEN_FIGHT")
	eq(s.battle_model.party.hp, floor_hp)
	eq(s.battle_model.draughts, 0)
	var run: Dictionary = s.battle_model.commands()[4]
	eq(String(run.id), "RUN")
	check(not bool(run.enabled), "RUN is greyed against the Warden")
	_free(pair)
	_restore()



func test_warden_soft_lock_wake_is_not_a_dead_end() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.party_hp = 20
	s.set_item_count("DRAUGHT", 0)
	_face_well(s)
	s._start_warden_sequence()
	_advance_all_text(s)
	eq(s.state, &"battle")
	var floor_hp := PartyStats.hp_floor(s.party_max_hp, 60)
	eq(s.party_hp, floor_hp)
	eq(s.battle_model.draughts, 0)
	check(_gs().has_checkpoint())
	check(s._wipe_choice_enabled("SYS_WIPE_WAKE_AT_CHECKPOINT"), "WAKE stays live")
	s.last_result = BattleModel.Result.LOSE
	s.result_choice = "SYS_WIPE_WAKE_AT_CHECKPOINT"
	s._wake_at_checkpoint()
	eq(s.state, &"field")
	eq(s.party_hp, floor_hp)
	eq(s.item_count("DRAUGHT"), 0)
	check(_gs().has_checkpoint(), "checkpoint remains after a wake")
	check(s._wipe_choice_enabled("SYS_WIPE_WAKE_AT_CHECKPOINT"))
	s._start_warden_sequence()
	_advance_all_text(s)
	eq(s.state, &"battle")
	eq(s.battle_model.party.hp, floor_hp)
	check(not bool(s.battle_model.commands()[4].enabled))
	_free(pair)
	_restore()


## The day well restores Edric only. Other members and the guest stay as they were.
func test_well_heals_edric_only_in_a_full_party() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 10, "mp_charges": [0], "gear": {"weapon": "IRONSWD"}}
	var edric := {"id": "EDRIC", "level": 3, "xp": 75, "hp": 10, "mp_charges": [0], "gear": {}}
	var guest := {"id": "SEFA", "level": 3, "xp": 0, "hp": 10, "mp_charges": [0], "gear": {"helm": "HOOD"}}
	_set_live_party(s, [nell, edric], guest)
	_face_well(s)
	s.open_well()
	var live: Dictionary = _gs().live
	eq(_ids_hp(live.party), [["NELL", 10], ["EDRIC", PartyStats.max_hp(edric)]])
	eq(int(live.guest.hp), 10, "guest is not healed")
	eq(s.party_hp, 10, "NELL is lead; session HP is unchanged")
	eq(live.party[1].gear, {}, "Edric empty gear is kept")
	eq(live.party[0].gear, {"weapon": "IRONSWD"})
	_free(pair)
	_restore()


## SG-32 / SG-29 / SG-36: the Warden checkpoint tops up Edric only, on live first,
## writes the full party and guest, and always includes a gear key.
func test_warden_checkpoint_tops_edric_only_and_writes_gear() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	var nell := {"id": "NELL", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2], "gear": {}}
	var edric := {"id": "EDRIC", "level": 3, "xp": 75, "hp": 20, "mp_charges": [2], "gear": {"armor": "LEATHER"}}
	var guest := {"id": "SEFA", "level": 3, "xp": 0, "hp": 30, "mp_charges": [2], "gear": {}}
	_set_live_party(s, [nell, edric], guest)
	s.set_item_count("DRAUGHT", 0)
	_face_well(s)
	s._start_warden_sequence()
	eq(_key(s), "CH1_WARDEN_PRE_01")
	eq(int(_gs().live.party[1].hp), 20, "Edric is not topped until the GIRL box closes")
	eq(int(_gs().live.party[0].hp), 20)
	eq(int(_gs().live.guest.hp), 30)
	_close_box(s)
	var floor_hp := PartyStats.hp_floor(PartyStats.max_hp(edric), 60)
	eq(_ids_hp(_gs().live.party), [["NELL", 20], ["EDRIC", floor_hp]], "NELL stays at 20; Edric is at the floor")
	eq(int(_gs().live.guest.hp), 30, "guest is not topped")
	check(_gs().has_checkpoint())
	var ck: Dictionary = _gs().load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	_assert_gear_keys(ck.data, "sg32 checkpoint")
	eq(_ids_hp(ck.data.party), _ids_hp(_gs().live.party), "file equals live")
	eq(int(ck.data.guest.hp), 30)
	eq(ck.data.party[0].gear, {})
	eq(ck.data.party[1].gear, {"armor": "LEATHER"})
	eq(ck.data.guest.gear, {})
	check(ck.data.party[0].gear != STARTING_GEAR)
	check(ck.data.party[1].gear != STARTING_GEAR)
	_advance_all_text(s)
	eq(s.state, &"battle")
	_free(pair)
	_restore()

func _pre_box_keys(s: PlaySession, cap: int = 8) -> Array:
	var keys: Array = []
	var n := 0
	while s.state == &"text" and n < cap:
		keys.append(_key(s))
		_close_box(s)
		n += 1
	return keys

func _lose_and_wake(s: PlaySession) -> void:
	s.last_result = BattleModel.Result.LOSE
	s.result_choice = "SYS_WIPE_WAKE_AT_CHECKPOINT"
	s._return_from_battle()

func _walk_in_at_well(s: PlaySession) -> void:
	_face_well(s)
	s.event_flags["ch1_dusk"] = 1
	s._on_trigger(s.field_model.map.trigger_at(Vector2i(9, 10), s.event_flags))

## QC-052 / bible 68b1a620: after WAKE, retries 1 and 2 show only PRECENTOR
## (CH1_WARDEN_PRE_03) then the fight. GIRL and SYSTEM never return. The
## SYSTEM-seen flag is stored in the checkpoint before the write. PRECENTOR
## plays before every attempt. A new run or an older slot may show SYSTEM again.
func test_qc052_wake_retry_skips_system_and_girl() -> void:
	_install()
	var pair := _session()
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.party_hp = 20
	s.set_item_count("DRAUGHT", 0)
	_walk_in_at_well(s)
	eq(_pre_box_keys(s), ["CH1_WARDEN_PRE_01", "CH1_WARDEN_PRE_02", "CH1_WARDEN_PRE_03"], "first walk-up: GIRL, SYSTEM, PRECENTOR")
	eq(s.state, &"battle")
	var ck: Dictionary = _gs().load_checkpoint()
	check(ck.ok, ck.get("error", ""))
	check(int(ck.data.event_flags.get(PlaySession.WARDEN_PRE_02_FLAG, 0)) == 1, "checkpoint flags include ch1_warden_pre_02_seen")
	for attempt in [1, 2]:
		_lose_and_wake(s)
		eq(s.state, &"field", "retry %d: WAKE returns to the field" % attempt)
		_walk_in_at_well(s)
		eq(_pre_box_keys(s), ["CH1_WARDEN_PRE_03"], "retry %d: only PRECENTOR, then the fight (bible 68b1a620)" % attempt)
		eq(s.state, &"battle", "retry %d: the fight starts after PRECENTOR" % attempt)
		check(s.battle_model != null and String(s.battle_model.formation) == "WARDEN_FIGHT")
	_free(pair)
	_restore()

