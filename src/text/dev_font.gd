## Draws text with the DEV 8x8 font sheet (assets/dev/font). Final font art replaces the sheet;
## the glyph order (FONT_CHARSET) stays.
class_name DevFont
extends RefCounted

const SHEET := "res://assets/dev/font/dev_font_8x8.png"
const COLS := 16

static var _tex: Texture2D

static func texture() -> Texture2D:
	if _tex == null:
		_tex = load(SHEET)
	return _tex

static func glyph_rect(c: String) -> Rect2:
	var i := TextFit.FONT_CHARSET.find(c)
	if i < 0:
		i = TextFit.FONT_CHARSET.find("?")
	return Rect2((i % COLS) * 8, (i / COLS) * 8, 8, 8)

static func draw(ci: CanvasItem, pos: Vector2i, text: String, color := Color.WHITE) -> void:
	var t := texture()
	var x := pos.x
	for c in text:
		ci.draw_texture_rect_region(t, Rect2(x, pos.y, 8, 8), glyph_rect(c), color)
		x += 8
