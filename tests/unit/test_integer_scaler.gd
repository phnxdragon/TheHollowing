extends TestCase
## Pass 11 §2 table + CC-01 worked examples. Scale from the live safe area.

func _phone(w: int, h: int, l: int, r: int, b: int) -> IntegerScaler.Layout:
	var win := Vector2i(w, h)
	return IntegerScaler.compute(win, IntegerScaler.safe_from_insets_pt(win, l, r, 0, b, 3))

func _pc(w: int, h: int) -> IntegerScaler.Layout:
	return IntegerScaler.compute(Vector2i(w, h), Rect2i(0, 0, w, h))

func test_iphone15_x4_not_x5() -> void:
	var l := _phone(2556, 1179, 59, 59, 20)
	eq(l.safe.size, Vector2i(2202, 1119), "safe area matches bible L3676")
	eq(l.scale, 4)
	eq(l.game_rect.size, Vector2i(1024, 896))
	# x5 would fit the raw framebuffer (1179 >= 1120) but not the safe area.
	check(IntegerScaler.compute(Vector2i(2556, 1179), Rect2i(0, 0, 2556, 1179)).scale == 5, "raw framebuffer would be x5")

func test_iphone14_x4() -> void:
	var l := _phone(2532, 1170, 47, 47, 20)
	eq(l.safe.size, Vector2i(2250, 1110))
	eq(l.scale, 4)

func test_iphone16pro_x5() -> void:
	var l := _phone(2622, 1206, 62, 62, 20)
	eq(l.safe.size, Vector2i(2250, 1146), "750x382 pt @3x")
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
	var l := _phone(2556, 1179, 59, 59, 20)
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
	for p in [[2556, 1179, 59, 59, 20], [2532, 1170, 47, 47, 20], [2622, 1206, 62, 62, 20]]:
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
	var l := _phone(2556, 1179, 59, 59, 20)
	eq(ThumbBarLayout.compute(l.right_bar, 3.0, 5, 6).rows, 5, "phone never grows past 5")

func test_left_handed_column() -> void:
	var l := _phone(2622, 1206, 62, 62, 20)
	var t := ThumbBarLayout.compute(l.left_bar, 3.0, 5, 5, false)
	check(t.fits)
	eq(l.game_rect.position.x - t.rows_px[0].end.x, 24, "8 pt from the image")
	check(l.left_bar.encloses(t.footer_px[0]))

func test_pc_can_use_more_rows() -> void:
	var l := _pc(1920, 1080)
	check(ThumbBarLayout.compute(l.right_bar, 1.0, 5, 12).rows > 5)
