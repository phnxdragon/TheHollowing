extends TestCase
## M1-13 Tamar stall (SG-07; SL rulings 2026-11-26 12:08 and 12:14 PT; UI/UX docs 8aa9b9f;
## sfx_buy M1 final 12:19 PT md5 c8e624b4). Bible c200bdd3.

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "TAMAR_DEV")
	return [world, s]

func _free(pair: Array) -> void:
	for n in [pair[1], pair[0]]:
		if n != null and is_instance_valid(n):
			n.free()

func _ga() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameAudio")

func _gs() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/GameSave")

func _close_box(s: PlaySession) -> void:
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})

## QC-030: after a box closes the menu is locked for SHOP_INPUT_LOCK_FRAMES.
func _release_lock(s: PlaySession) -> void:
	var n := int(MenuFormat.rule("SHOP_INPUT_LOCK_FRAMES"))
	for _i in n:
		s._tick_shop()

func _key(s: PlaySession) -> String:
	return String(s.text.model.current().get("key", ""))

## Open the stall and dismiss the intro box: buy list up.
func _open(s: PlaySession) -> void:
	s.open_shop("TAMAR_STALL")
	eq(s.state, &"text")
	eq(_key(s), "CH1_STALL_01")
	eq(s.text.model.full_text(), "DRAUGHTS and BITTERS.\nPilgrims bought the rest.")
	_close_box(s)
	_release_lock(s)
	eq(s.state, &"shop")
	eq(s.shop_phase, &"list")

func test_rows_use_data_prices_and_row_5_is_leave() -> void:
	eq(MenuFormat.shop_row("DRAUGHT", 25), "DRAUGHT   25G")
	eq(MenuFormat.shop_row("BITTERS", 20), "BITTERS   20G")
	eq(MenuFormat.shop_row("DRAUGHT", 25).length(), 13)
	var m := ShopModel.new("TAMAR_STALL", 50, [])
	var l := m.labels()
	eq(l.size(), 5)
	eq(l[0], "DRAUGHT   25G")
	eq(l[1], "BITTERS   20G")
	eq(l[2], "")
	eq(l[3], "")
	eq(l[4], "LEAVE")
	eq(int(m.stock_rows[0].price), int(DataTables.row("res://data/items/items.csv", "DRAUGHT").price))
	check(not m.selectable(2) and not m.selectable(3), "rows 3-4: no hit area")
	m.cursor = 1
	m.move(1)
	eq(m.cursor, 4, "DOWN from BITTERS skips empty rows to LEAVE")
	m.move(1)
	eq(m.cursor, 0, "wraps to DRAUGHT")

func test_shop_stack_cap_is_9_and_display_cap_stays_99() -> void:
	eq(MenuFormat.shop_stack_cap(), 9)
	eq(MenuFormat.stack_cap(), 99)

func test_ch1_stall_05_exact_bible_text() -> void:
	var r := DataTables.row("res://data/text/strings_en.csv", "CH1_STALL_05")
	eq(String(r.text), "Your pack's full.")
	eq(String(r.speaker), "STALL KEEPER")

func test_starting_purse_50_and_buy_one_draught() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	eq(s.geld, 50, "Pass 9 §1")
	eq(int(_gs().live["geld"]), 50)
	_open(s)
	var ga := _ga()
	ga.last_sfx = ""
	eq(s.shop_confirm(0), ShopModel.Result.BOUGHT)
	eq(ga.last_sfx, "SFX_BUY")
	eq(s.geld, 25)
	eq(s.shop_model.count_of("DRAUGHT"), 2, "start 1 + one confirm")
	eq(int(_gs().live["geld"]), 25)
	eq(_gs().live["items"], [["DRAUGHT", 2]])
	eq(s.state, &"text")
	eq(_key(s), "CH1_STALL_02")
	# double-buy guard: confirm while the reply box is up does nothing
	ga.last_sfx = ""
	eq(s.shop_confirm(0), ShopModel.Result.NONE)
	eq(s.geld, 25)
	eq(ga.last_sfx, "")
	_close_box(s)
	eq(s.state, &"shop", "dismiss returns to the list")
	eq(s.shop_model.cursor, 0, "same cursor")
	_free(pair)

func test_cant_afford_is_silent_and_stays_in_menu() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	s.geld = 10
	_open(s)
	var ga := _ga()
	ga.last_sfx = ""
	eq(s.shop_confirm(0), ShopModel.Result.NO_GELD)
	eq(_key(s), "CH1_STALL_03")
	eq(s.text.model.full_text(), "Geld first, sellsword.")
	eq(ga.last_sfx, "", "no sfx_error, no sfx_buy")
	eq(s.geld, 10)
	_close_box(s)
	eq(s.state, &"shop")
	check(s.shop_model.selectable(0), "row stays enabled")
	_free(pair)

func test_full_stack_9_says_pack_full_silent_stays_in_menu() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	s.items = [["DRAUGHT", 9]]
	_open(s)
	var ga := _ga()
	ga.last_sfx = ""
	eq(s.shop_confirm(0), ShopModel.Result.FULL)
	eq(_key(s), "CH1_STALL_05")
	eq(s.text.model.full_text(), "Your pack's full.")
	eq(ga.last_sfx, "")
	eq(s.geld, 50)
	eq(s.shop_model.count_of("DRAUGHT"), 9)
	_close_box(s)
	_release_lock(s)
	eq(s.state, &"shop")
	# BITTERS still buys
	eq(s.shop_confirm(1), ShopModel.Result.BOUGHT)
	eq(s.geld, 30)
	_free(pair)

func test_buy_up_to_nine_then_full() -> void:
	var m := ShopModel.new("TAMAR_STALL", 999, [])
	for i in 9:
		eq(m.confirm(1), ShopModel.Result.BOUGHT)
	eq(m.count_of("BITTERS"), 9)
	eq(m.confirm(1), ShopModel.Result.FULL)
	eq(m.geld, 999 - 9 * 20)

func test_leave_row_and_back_play_farewell_then_field() -> void:
	for how in ["row", "back"]:
		var pair := _session()
		var s: PlaySession = pair[1]
		_open(s)
		if how == "row":
			s.shop_tap(4)   # first tap highlights LEAVE
			eq(s.state, &"shop")
			s.shop_tap(4)   # second tap confirms
		else:
			s.shop_leave()  # footer BACK / CANCEL
		eq(s.state, &"text", how)
		eq(_key(s), "CH1_STALL_04", how)
		eq(s.text.model.full_text(), "Back before dusk.\nI close at the bell.")
		_close_box(s)
		eq(s.state, &"field", how)
		check(s.shop_model == null, how)
		_free(pair)

func test_tap_q1_highlight_then_confirm_and_empty_rows_inert() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	_open(s)
	s.shop_tap(2)
	eq(s.shop_model.cursor, 0, "empty row: no hit area")
	eq(s.state, &"shop")
	s.shop_tap(1)
	eq(s.shop_model.cursor, 1)
	eq(s.geld, 50, "first tap only highlights")
	s.shop_tap(1)
	eq(s.geld, 30, "tap on the highlighted row confirms")
	_free(pair)

func test_cancel_advances_stall_boxes_only_when_opted_in() -> void:
	var rows := [DataTables.row("res://data/text/strings_en.csv", "CH1_STALL_02")]
	var on := TextBoxModel.new(rows, "EDRIC")
	on.cancel_advances = true
	on.start()
	for i in 200:
		on.tick({})
	eq(on.phase, TextBoxModel.Phase.WAIT)
	on.tick({"cancel": true})
	check(not on.active(), "CANCEL advances a stall box")
	var off := TextBoxModel.new(rows, "EDRIC")
	off.start()
	for i in 200:
		off.tick({})
	off.tick({"cancel": true})
	check(off.active(), "other boxes unchanged")
	var pair := _session()
	var s: PlaySession = pair[1]
	s.open_shop("TAMAR_STALL")
	check(s.text.model.cancel_advances, "shop boxes opt in")
	_free(pair)

func test_stall_gone_after_dusk() -> void:
	eq(ShopModel.stock("TAMAR_STALL", {"ch1_dusk": 1}).size(), 0)
	eq(ShopModel.stock("TAMAR_STALL", {}).size(), 2)
	var pair := _session()
	var s: PlaySession = pair[1]
	s.event_flags["ch1_dusk"] = 1
	s.open_shop("TAMAR_STALL")
	eq(s.state, &"field")
	check(s.shop_model == null)
	_free(pair)

func test_geld_counter_lines() -> void:
	eq(ShopModel.geld_lines(50), PackedStringArray(["GELD", "50"]))
	eq(ShopModel.geld_lines(5000000)[1], "999999", "cap Pass 11 §5")

func test_sfx_buy_import_is_hash_locked() -> void:
	var r := DataTables.row("res://data/audio/sfx.csv", "SFX_BUY")
	eq(String(r.file), "res://assets/audio/sfx/sfx_buy.wav")
	eq(String(r.loop), "0")
	eq(FileAccess.get_md5("res://assets/audio/sfx/sfx_buy.wav"), "c8e624b4456db4524982ae0deb4b1a9b")
	check(FileAccess.get_file_as_string("res://assets/audio/import_manifest.md5").contains(
		"c8e624b4456db4524982ae0deb4b1a9b  assets/audio/sfx/sfx_buy.wav"))
	check(load("res://assets/audio/sfx/sfx_buy.wav") != null)
