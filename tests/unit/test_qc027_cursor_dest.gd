extends TestCase
## QC-027: dest rects are a positive 8×8 at each tile origin. Flipping via a negative
## dest size was drawing TR/BL/BR 8 px outside the 12:10 position (TL was already correct).

func _view(formation: String) -> BattleView:
	var rng := Pcg32.new()
	rng.seed_with(7, 0x4650)
	var bv := BattleView.new()
	bv.setup(BattleModel.new(formation, rng))
	(Engine.get_main_loop() as SceneTree).root.add_child(bv)
	return bv

func _assert_corners(bv: BattleView, expect: Dictionary, tap: Rect2i, label: String) -> void:
	var dests: Dictionary = bv.cursor_dest_rects()
	var tiles := bv.cursor_tiles()
	eq(dests.size(), 4, label)
	for t in tiles:
		var r: Rect2i = dests[t.corner]
		eq(r, Rect2i(t.pos, Vector2i(8, 8)), "%s %s dest is +8×8 at the origin" % [label, t.corner])
		eq(r.position, Vector2i(expect[t.corner][0], expect[t.corner][1]), "%s %s origin" % [label, t.corner])
		# the old bug: dest pos was origin + 8 on each flipped axis
		if t.flip_h:
			check(r.position.x != t.pos.x + 8, "%s %s must not shift dest x by +8" % [label, t.corner])
			check(r.size.x > 0, "%s %s dest width is positive" % [label, t.corner])
		if t.flip_v:
			check(r.position.y != t.pos.y + 8, "%s %s must not shift dest y by +8" % [label, t.corner])
			check(r.size.y > 0, "%s %s dest height is positive" % [label, t.corner])
	# brackets sit 1 px outside the tap frame: innermost rest arm at fx-1 / fx+fw, fy-1 / fy+fh
	eq(dests["tl"].position.x + 3, tap.position.x - 1, "%s TL innermost x" % label)
	eq(dests["tr"].position.x + 4, tap.end.x, "%s TR innermost x (fx+fw)" % label)
	eq(dests["tl"].position.y + 3, tap.position.y - 1, "%s TL innermost y" % label)
	eq(dests["bl"].position.y + 4, tap.end.y, "%s BL innermost y (fy+fh)" % label)
	# source region is a positive, in-bounds 8×8 (flips are pre-rendered frames, QC-027)
	var srcs: Dictionary = bv.cursor_src_rects()
	for c in ["tl", "tr", "bl", "br"]:
		var s: Rect2 = srcs[c]
		check(s.size.x > 0 and s.size.y > 0, "%s %s src is positive" % [label, c])
		check(s.position.x >= 0 and s.position.x + s.size.x <= 16, "%s %s src x in the 16×8 strip" % [label, c])
		check(s.position.y >= 0 and s.position.y + s.size.y <= 8, "%s %s src y in the 16×8 strip" % [label, c])

func test_dunerat_dest_rects_match_12_10() -> void:
	var bv := _view("ROAD_TUTORIAL")
	bv._confirm_command(0)  # FIGHT, enemy 1
	eq(bv.tap_frame_rect(), Rect2i(30, 78, 36, 36))
	_assert_corners(bv, {"tl": [26, 74], "tr": [62, 74], "bl": [26, 110], "br": [62, 110]},
		bv.tap_frame_rect(), "dunerat1")
	# enemy 2
	bv.target_index = 1
	eq(bv.tap_frame_rect(), Rect2i(94, 78, 36, 36))
	_assert_corners(bv, {"tl": [90, 74], "tr": [126, 74], "bl": [90, 110], "br": [126, 110]},
		bv.tap_frame_rect(), "dunerat2")
	bv.free()

func test_warden_and_party_dest_rects() -> void:
	var bv := _view("WARDEN_FIGHT")
	bv._confirm_command(0)
	eq(bv.tap_frame_rect(), Rect2i(48, 64, 64, 64))
	_assert_corners(bv, {"tl": [44, 60], "tr": [108, 60], "bl": [44, 124], "br": [108, 124]},
		bv.tap_frame_rect(), "warden")
	bv._cancel_target()
	bv.model.draughts = 1
	var item_i := -1
	for i in bv.model.commands().size():
		if String(bv.model.commands()[i].id) == "ITEM":
			item_i = i
			break
	bv._confirm_command(item_i)
	eq(bv.tap_frame_rect(), Rect2i(204, 7, 33, 33))
	_assert_corners(bv, {"tl": [200, 3], "tr": [233, 3], "bl": [200, 36], "br": [233, 36]},
		bv.tap_frame_rect(), "party")
	bv.free()
