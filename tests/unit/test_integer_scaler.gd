extends TestCase
## Pass 11 §2 table + CC-01 worked examples. Scale from the live safe area.

func _phone(w: int, h: int, l: int, r: int, b: int) -> IntegerScaler.Layout:
	var win := Vector2i(w, h)
	return IntegerScaler.compute(win, IntegerScaler.safe_from_insets_pt(win, l, r, 0, b, 3))

func _pc(w: int, h: int) -> IntegerScaler.Layout:
	return IntegerScaler.compute(Vector2i(w, h), Rect2i(0, 0, w, h))

func test_iphone15_x4_not_x5() -> void:
	var l := _phone(2556, 1179, 59, 59, 21)
	eq(l.safe.size, Vector2i(2202, 1116), "safe area matches bible L3676")
	eq(l.scale, 4)
	eq(l.game_rect.size, Vector2i(1024, 896))
	# x5 would fit the raw framebuffer (1179 >= 1120) but not the safe area.
	check(IntegerScaler.compute(Vector2i(2556, 1179), Rect2i(0, 0, 2556, 1179)).scale == 5, "raw framebuffer would be x5")

func test_iphone14_x4() -> void:
	var l := _phone(2532, 1170, 47, 47, 21)
	eq(l.safe.size, Vector2i(2250, 1107))
	eq(l.scale, 4)

func test_iphone16pro_x5() -> void:
	var l := _phone(2622, 1206, 62, 62, 21)
	eq(l.safe.size, Vector2i(2250, 1143), "750x381 pt @3x")
	eq(l.scale, 5)
	eq(l.game_rect.size, Vector2i(1280, 1120))

func test_pc_1080p_x4() -> void:
	eq(_pc(1920, 1080).scale, 4)

func test_pc_720p_x3() -> void:
	eq(_pc(1280, 720).scale, 3)

func test_bible_table_rows() -> void:
	eq(_pc(2560, 1440).scale, 6, "1440p")
	eq(_pc(3840, 2160).scale, 9, "4K")
	eq(_pc(1280, 800).scale, 3, "Steam Deck")
	eq(_pc(2400, 1080).scale, 4, "Android 2400x1080")
	eq(_pc(2048, 1536).scale, 6, "tablet")

func test_image_inside_safe_area_and_bars() -> void:
	var l := _phone(2556, 1179, 59, 59, 21)
	check(l.safe.encloses(l.game_rect), "image never enters an inset")
	check(not l.game_rect.intersects(l.left_bar) and not l.game_rect.intersects(l.right_bar), "bars never cover the image")
	eq(l.left_bar.size.x + l.right_bar.size.x + l.game_rect.size.x, l.safe.size.x)
	check(l.left_bar.size.x >= 0 and l.right_bar.size.x >= 0)

func test_too_small_window_clamps_to_x1() -> void:
	var l := _pc(200, 100)
	eq(l.scale, 1)
	check(not l.fits)

func test_thumb_column_364pt() -> void:
	eq(ThumbBarLayout.column_height_pt(5), 364)

func test_thumb_column_fits_iphone15_and_14() -> void:
	for p in [[2556, 1179, 59, 59, 21], [2532, 1170, 47, 47, 21], [2622, 1206, 62, 62, 21]]:
		var l := _phone(p[0], p[1], p[2], p[3], p[4])
		var t := ThumbBarLayout.compute(l.right_bar, 3.0)
		check(t.fits, "column fits %s" % [p])
		eq(t.rows, 5)
		eq(t.rows_px[0].size.y, 168, "56 pt @3x")
		eq(t.footer_px[0].size.y, 132, "44 pt @3x")
		eq(t.footer_px.size(), 3)
		check(l.right_bar.encloses(t.rows_px[4]) and l.right_bar.encloses(t.footer_px[2]), "inside bar")
		check(not t.rows_px[4].intersects(l.game_rect), "never over the image")
		# >= 8 pt (24 px) between adjacent rows
		eq(t.rows_px[1].position.y - t.rows_px[0].end.y, 24)
		eq(t.footer_px[0].position.y - t.rows_px[4].end.y, 24)

func test_thumb_column_six_rows_would_not_fit_iphone15() -> void:
	# CC-01: 6 x 56 pt rows + gaps = 376 pt > 373 pt safe height
	check(6 * 56 + 5 * 8 > 373)
	var l := _phone(2556, 1179, 59, 59, 21)
	eq(ThumbBarLayout.compute(l.right_bar, 3.0, 5, 6).rows, 5, "phone never grows past 5")

func test_left_handed_column() -> void:
	var l := _phone(2622, 1206, 62, 62, 21)
	var t := ThumbBarLayout.compute(l.left_bar, 3.0, 5, 5, false)
	check(t.fits)
	eq(l.game_rect.position.x - t.rows_px[0].end.x, 24, "8 pt from the image")
	check(l.left_bar.encloses(t.footer_px[0]))

func test_pc_can_use_more_rows() -> void:
	var l := _pc(1920, 1080)
	check(ThumbBarLayout.compute(l.right_bar, 1.0, 5, 12).rows > 5)

## Pass 11 §6 (decisions log 2026-11-26, APPROVED): touchscreen PC column capped at 240 DIP.
func test_pc_column_capped_at_240_dip() -> void:
	eq(ThumbBarLayout.pc_col_max_pt(), 240)
	var l := _pc(1920, 1080)
	var full := ThumbBarLayout.compute(l.right_bar, 1.0, 5, 12)
	check(full.rows_px[0].size.x > 240, "uncapped would be a %d px slab" % full.rows_px[0].size.x)
	for pt in [1.0, 1.5, 2.0]:
		var t := ThumbBarLayout.compute(l.right_bar, pt, 5, 12, true, ThumbBarLayout.pc_col_max_pt())
		check(t.rows_px[0].size.x <= int(240 * pt), "row width <= 240 DIP at %s" % pt)
		eq(t.rows_px[0].position.x - l.game_rect.end.x, int(ceil(8 * pt)), "8 DIP from the image")
		check(l.right_bar.encloses(t.rows_px[0]) and l.right_bar.encloses(t.footer_px[2]))
		check(t.fits, "fits at %s" % pt)
	# left-hand mode: hugs the image on the other side
	var lt := ThumbBarLayout.compute(l.left_bar, 1.0, 5, 12, false, 240)
	eq(l.game_rect.position.x - lt.rows_px[0].end.x, 8)
	eq(lt.rows_px[0].size.x, 240)
	# phones are never capped: full bar width as before
	var ph := _phone(2556, 1179, 59, 59, 21)
	eq(ThumbBarLayout.compute(ph.right_bar, 3.0).rows_px[0].size.x, ph.right_bar.size.x - 24)


func test_image_pos_converts_window_px_to_game_px() -> void:
	var l := _phone(2556, 1179, 59, 59, 21)
	eq(l.scale, 4)
	eq(l.image_pos(Vector2(-1, -1)), Vector2i(-1, -1))
	var origin := Vector2(l.game_rect.position)
	eq(l.image_pos(origin), Vector2i(0, 0))
	# Warden top-left (48,64) in game px
	var warden := origin + Vector2(48, 64) * l.scale
	eq(l.image_pos(warden), Vector2i(48, 64))
	eq(l.image_pos(Vector2(l.game_rect.end)), Vector2i(-1, -1), "end is outside")

func test_game_over_sidebar_rows_match_battle_command_rows() -> void:
	# G-02 / UI/UX: WAKE AT CHECKPOINT and LOAD SAVE are side-bar rows 1 and 2,
	# 188.33x56 pt on iPhone 15 (same as battle commands), 8 pt gap. From data.
	eq(ThumbBarLayout.row_pt(), 56)
	eq(ThumbBarLayout.gap_pt(), 8)
	eq(DataTables.int_of("res://data/ui/touch_rules.csv", "TOUCH_ROW_PT"), 56)
	eq(DataTables.int_of("res://data/ui/touch_rules.csv", "TOUCH_GAP_PT"), 8)
	var l := _phone(2556, 1179, 59, 59, 21)
	var col := ThumbBarLayout.compute(l.right_bar, 3.0)
	eq(col.rows_px.size() >= 2, true)
	# 196.33 pt bar - 8 pt margin = 188.33 pt; @3x that's 565 px, 56 pt = 168 px, 8 pt = 24 px
	eq(col.rows_px[0].size, Vector2i(l.right_bar.size.x - 24, 168))
	eq(col.rows_px[1].size, col.rows_px[0].size)
	eq(col.rows_px[1].position.y - col.rows_px[0].end.y, 24, "8 pt gap")
	var width_pt := col.rows_px[0].size.x / 3.0
	check(abs(width_pt - 188.33) < 0.02, "width %s pt" % width_pt)
