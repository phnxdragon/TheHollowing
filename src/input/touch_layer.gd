## Touch layer (Pass 11 §6). Native-resolution Control over the whole window; draws the
## side-bar controls and turns touches into abstract actions via GameInput. Never draws
## over the 256x224 image. Modes:
##   FIELD: D-pad in the left bar, A(CONFIRM)/B(CANCEL)/MENU in the right (mirrored when
##          left-handed). Taps on the map do nothing (no tap-to-walk in v1).
##   MENU:  thumb column (5 rows + footer on phones, CC-01). Row tap = select, second
##          tap on the highlighted row = CONFIRM. Footer = PAGE_L, PAGE_R, BACK.
##   TEXT:  tap anywhere advances (CONFIRM); holding speeds text (CANCEL held). The text
##          engine enforces that holds are never skipped.
##   NAMING: no CONFIRM/CANCEL inject (QC-012). Grid taps are image_tap; row 5 is END
##          (Q1); footer is ABC / abc / BACK (one tap). Confirm-box: YES/NO rows, BACK=NO.
## PC: mouse works as touch through emulate_touch_from_mouse.
class_name TouchLayer
extends Control

enum Mode { FIELD, MENU, TEXT, NAMING }

signal naming_cmd(cmd: StringName)

var mode := Mode.FIELD
var column := ThumbColumn.new()
var labels: PackedStringArray = []
var naming_confirm := false
var geld := -1               # M1-13: >= 0 draws the GELD counter on the opposite bar (MENU mode)
var _display: GameDisplay
var _col: ThumbBarLayout.Result
var _dpad_center := Vector2.ZERO
var _dpad_size := 0.0
var _buttons: Array = []    # [[Rect2, action]]
var _held := {}             # touch index -> action

func attach(display: GameDisplay) -> void:
	_display = display
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.layout_changed.connect(func(_l): _relayout())
	_relayout()

func set_mode(m: Mode) -> void:
	_release_all()
	mode = m
	queue_redraw()

func set_items(item_labels: PackedStringArray, highlight: int = 0) -> void:
	labels = item_labels
	column.set_items(item_labels.size(), highlight)
	queue_redraw()

## M1-13 GELD counter (ruling 12:08 PT (3)): top of the opposite side bar, top-aligned with
## row 1, same column width, mirrored from the thumb column. Not a hit target.
func set_geld(amount: int) -> void:
	geld = amount
	queue_redraw()

func geld_rect() -> Rect2:
	if _col == null or _col.rows_px.is_empty() or _display == null or _display.layout == null:
		return Rect2()
	var r0 := Rect2(_col.rows_px[0])
	var tb := Rect2(_thumb_bar())
	var db := Rect2(_dpad_bar())
	# mirror the row's offset from the thumb bar's outer (safe-edge) side onto the opposite bar
	var x := db.position.x + (tb.end.x - r0.end.x) if GameInput.handedness != &"left" else db.end.x - (r0.position.x - tb.position.x) - r0.size.x
	return Rect2(x, r0.position.y, r0.size.x, r0.size.y)

func _thumb_bar() -> Rect2i:
	var l := _display.layout
	return l.left_bar if GameInput.handedness == &"left" else l.right_bar

func _dpad_bar() -> Rect2i:
	var l := _display.layout
	return l.right_bar if GameInput.handedness == &"left" else l.left_bar

func _relayout() -> void:
	if _display == null or _display.layout == null:
		return
	var pt := _display.pt_scale()
	var phone := OS.has_feature("mobile")
	_col = ThumbBarLayout.compute(_thumb_bar(), pt, ThumbBarLayout.PHONE_ROWS,
		ThumbBarLayout.PHONE_ROWS if phone else 12, GameInput.handedness != &"left",
		0 if phone else ThumbBarLayout.pc_col_max_pt())
	column.rows_per_page = _col.rows
	var db := _dpad_bar()
	_dpad_size = minf(db.size.x, db.size.y) * 0.8
	_dpad_center = Vector2(db.get_center())
	_buttons.clear()
	var tb := _thumb_bar()
	var b := ThumbBarLayout.ROW_PT * pt
	var c := Vector2(tb.get_center())
	_buttons.append([Rect2(c + Vector2(-b / 2, -b * 1.75), Vector2(b, b)), &"menu"])
	_buttons.append([Rect2(c + Vector2(-b / 2, -b / 2), Vector2(b, b)), &"confirm"])
	_buttons.append([Rect2(c + Vector2(-b / 2, b * 0.75), Vector2(b, b)), &"cancel"])
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_press(t.index, t.position)
		else:
			_release(t.index)
	elif ev is InputEventScreenDrag and mode == Mode.FIELD:
		var d := ev as InputEventScreenDrag
		var a := TouchPad.dpad_action(d.position, _dpad_center, _dpad_size)
		if _held.get(d.index, &"") != a:
			_release(d.index)
			if a != &"":
				_held[d.index] = a
				GameInput.inject(a, true)

func _press(idx: int, p: Vector2) -> void:
	match mode:
		Mode.TEXT:
			GameInput.inject_tap(&"confirm")
			_held[idx] = &"cancel"   # holding speeds text (never skips holds)
			GameInput.inject(&"cancel", true)
		Mode.NAMING:
			_press_naming(p)
		Mode.FIELD:
			var a := TouchPad.dpad_action(p, _dpad_center, _dpad_size)
			if a == &"":
				for b in _buttons:
					if (b[0] as Rect2).has_point(p):
						a = b[1]
			if a != &"":
				_held[idx] = a
				GameInput.inject(a, true)
		Mode.MENU:
			var out := {}
			for i in _col.rows_px.size():
				if Rect2(_col.rows_px[i]).has_point(p):
					out = column.tap_row(i)
			for i in _col.footer_px.size():
				if Rect2(_col.footer_px[i]).has_point(p):
					out = column.tap_footer(i)
			if bool(out.get("deny", false)):
				_play_error_sfx()
			elif out.has("select"):
				GameInput.select(out["select"])
			elif out.has("action"):
				GameInput.inject_tap(out["action"])
			elif out.is_empty() and _display and _display.layout:
				var ip: Vector2i = _display.layout.image_pos(p)
				if ip.x >= 0:
					GameInput.image_tap(ip)
			queue_redraw()

func _press_naming(p: Vector2) -> void:
	# Column first (off-image), then the 256×224 grid. Nothing injects CONFIRM or CANCEL.
	if _col != null:
		if naming_confirm:
			for i in _col.rows_px.size():
				if i <= 1 and Rect2(_col.rows_px[i]).has_point(p):
					var out: Dictionary = column.tap_row(i)
					if out.has("select"):
						naming_cmd.emit(&"yes_focus" if int(out["select"]) == 0 else &"no_focus")
					elif out.get("action") == &"confirm":
						naming_cmd.emit(&"yes" if column.highlighted == 0 else &"no")
					queue_redraw()
					return
			for i in _col.footer_px.size():
				if Rect2(_col.footer_px[i]).has_point(p):
					if i == 2:
						naming_cmd.emit(&"no")
					else:
						_play_error_sfx()
					queue_redraw()
					return
		else:
			for i in _col.rows_px.size():
				if i == 4 and Rect2(_col.rows_px[i]).has_point(p):
					var out: Dictionary = column.tap_row(i)
					if out.has("select") or out.get("action") == &"confirm":
						naming_cmd.emit(&"end")
					queue_redraw()
					return
			for i in _col.footer_px.size():
				if Rect2(_col.footer_px[i]).has_point(p):
					if i == 0:
						naming_cmd.emit(&"page1")
					elif i == 1:
						naming_cmd.emit(&"page2")
					elif i == 2:
						naming_cmd.emit(&"back")
					queue_redraw()
					return
	if _display and _display.layout:
		var ip: Vector2i = _display.layout.image_pos(p)
		if ip.x >= 0:
			GameInput.image_tap(ip)

func _release(idx: int) -> void:
	if _held.has(idx):
		GameInput.inject(_held[idx], false)
		_held.erase(idx)

func _release_all() -> void:
	for i in _held.keys():
		_release(i)

func _play_error_sfx() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("play_sfx"):
		ga.play_sfx("SFX_ERROR")

func _draw_row_text(rect: Rect2i, text: String, color: Color) -> void:
	if text == "":
		return
	var scale := DevFont.fit_scale(text, maxi(1, rect.size.x - 8), maxi(1, rect.size.y - 8))
	var w := 8 * text.length() * scale
	var h := 8 * scale
	var pos := Vector2i(rect.position.x + (rect.size.x - w) / 2, rect.position.y + (rect.size.y - h) / 2)
	DevFont.draw_scaled(self, pos, text, scale, color)

func _draw() -> void:
	if _col == null:
		return
	var col := Color(1, 1, 1, 0.25)
	var hi := Color(1, 1, 1, 0.55)
	var dim := Color(1, 1, 1, 0.12)
	match mode:
		Mode.MENU, Mode.NAMING:
			for i in _col.rows_px.size():
				var on := i < column.visible_rows()
				var idx := column.page * column.rows_per_page + i
				if on:
					draw_rect(Rect2(_col.rows_px[i]), hi if idx == column.highlighted else col)
					var lab := labels[idx] if idx < labels.size() else ""
					_draw_row_text(_col.rows_px[i], lab, Color.WHITE)
			var foot := PackedStringArray(["ABC", "abc", "BACK"]) if mode == Mode.NAMING else PackedStringArray(["<", ">", "BACK"])
			for i in _col.footer_px.size():
				var enabled := true
				if mode == Mode.NAMING:
					enabled = not naming_confirm or i == 2
				elif i == 0:
					enabled = column.can_page_l()
				elif i == 1:
					enabled = column.can_page_r()
				draw_rect(Rect2(_col.footer_px[i]), col if enabled else dim)
				_draw_row_text(_col.footer_px[i], foot[i] if i < foot.size() else "", Color.WHITE if enabled else Color(1, 1, 1, 0.45))
			if mode == Mode.MENU and geld >= 0:
				_draw_geld()
		Mode.FIELD:
			draw_rect(Rect2(_dpad_center - Vector2(_dpad_size, _dpad_size) / 2, Vector2(_dpad_size, _dpad_size)), col, false, 2.0)
			for b in _buttons:
				draw_rect(b[0], col)

## 8x8 font, "GELD" on line 1, amount right-aligned on line 2 (no taps; _press never reads it).
## Scale 3 matches the sheet; x3 vs x4 still needs a device check (shop.md).
func _draw_geld() -> void:
	var r := geld_rect()
	if r.size.x <= 0:
		return
	var lines := ShopModel.geld_lines(geld)
	var s := 3      # PLACEHOLDER: sheet draws x3 for readability; x3/x4 needs a device check
	var pad := 8    # PLACEHOLDER inset (shop.md gives the column rect, not the text inset)
	DevFont.draw_scaled(self, Vector2i(int(r.position.x) + pad, int(r.position.y) + pad), lines[0], s, Color.WHITE)
	var w := 8 * lines[1].length() * s
	DevFont.draw_scaled(self, Vector2i(int(r.end.x) - pad - w, int(r.position.y) + pad + 8 * s + 4), lines[1], s, Color.WHITE)
