extends TestCase
## QC-030 / SG-16 (bible 0678f6a9): after a shop reply box closes, the menu ignores input
## for 10 frames (PLACEHOLDER) and a touch buy counts only if its press started after the
## box closed. A fast double tap buys nothing.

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

func _close_box(s: PlaySession) -> void:
	s.text.model.phase = TextBoxModel.Phase.DONE
	s._on_text_done({})

func _open_locked(s: PlaySession) -> void:
	s.open_shop("TAMAR_STALL")
	_close_box(s)
	eq(s.state, &"shop")
	eq(s.shop_phase, &"list")
	check(s.shop_input_locked())
	eq(s._shop_lock_left, 10)

func test_lock_is_placeholder_10() -> void:
	eq(int(MenuFormat.rule("SHOP_INPUT_LOCK_FRAMES")), 10)
	eq(DataTables.row("res://data/ui/menu_rules.csv", "SHOP_INPUT_LOCK_FRAMES").status, "PLACEHOLDER")

func test_confirm_is_ignored_for_10_frames_then_buys() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	_open_locked(s)
	var ga := _ga()
	ga.last_sfx = ""
	eq(s.geld, 50)
	# still locked on the 10th ignore frame
	for i in 10:
		eq(s.shop_confirm(0), ShopModel.Result.NONE, "frame %d of the lock" % i)
		eq(s.geld, 50)
		eq(ga.last_sfx, "")
		s._tick_shop()
	eq(s._shop_lock_left, 0)
	check(not s.shop_input_locked())
	eq(s.shop_confirm(0), ShopModel.Result.BOUGHT)
	eq(s.geld, 25)
	eq(ga.last_sfx, "SFX_BUY")
	_free(pair)

func test_fast_double_tap_after_reply_buys_nothing() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	_open_locked(s)
	# first, wait out the intro lock and buy once so a reply box is up
	for i in 10:
		s._tick_shop()
	eq(s.shop_confirm(0), ShopModel.Result.BOUGHT)
	eq(s.geld, 25)
	eq(s.state, &"text")
	# the second tap of a double-tap closes the box and (without the lock) would buy again
	_close_box(s)
	eq(s.state, &"shop")
	eq(s.shop_input_locked(), true)
	s.shop_tap(0)
	eq(s.shop_confirm(0), ShopModel.Result.NONE)
	eq(s.geld, 25, "press that started as the box closed does not buy")
	# even after the lock, that press is gone: a new press is required
	for i in 10:
		s._tick_shop()
	eq(s.geld, 25, "no deferred buy after the lock")
	eq(s.shop_confirm(0), ShopModel.Result.BOUGHT, "a new press after the lock still buys")
	eq(s.geld, 0)
	_free(pair)

func test_touch_press_during_lock_does_not_buy_after() -> void:
	var pair := _session()
	var s: PlaySession = pair[1]
	_open_locked(s)
	# a press that arrives during the lock is dropped and does not fire after frame 10
	s._on_shop_select(0)
	eq(s._shop_select, 0)
	s._tick_shop()
	eq(s._shop_select, -1, "select dropped while locked")
	eq(s.geld, 50)
	for i in 9:
		s._tick_shop()
	eq(s._shop_lock_left, 0)
	# no GameInput, so _tick_shop will not invent a confirm; geld stays
	s._tick_shop()
	eq(s.geld, 50)
	_free(pair)
