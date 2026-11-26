## Whole-number scaler math (Pass 11 §2; CC-01 locked 2026-11-25). Pure, no node deps.
## Scale = largest integer that fits the 256x224 image inside the LIVE safe area in
## device pixels (never the raw framebuffer). The image is centred in the safe area;
## everything else is letterbox/pillarbox. Side bars = the safe-area strips left and
## right of the image (touch UI lives there at native resolution, §6).
## Display Zoom is unsupported for M1 (§2): no special handling.
class_name IntegerScaler
extends RefCounted

const BASE := Vector2i(256, 224)

## window: full window/framebuffer size in px. safe: safe-area rect in window px
## (PC: Rect2i(0, 0, window)). Returns a Layout.
static func compute(window: Vector2i, safe: Rect2i, base: Vector2i = BASE) -> Layout:
	var l := Layout.new()
	l.window = window
	l.safe = safe.intersection(Rect2i(Vector2i.ZERO, window)) if safe.has_area() else Rect2i(Vector2i.ZERO, window)
	var sx := l.safe.size.x / base.x
	var sy := l.safe.size.y / base.y
	l.scale = maxi(1, mini(sx, sy))
	l.fits = sx >= 1 and sy >= 1
	var size := base * l.scale
	# Centre inside the safe area (integer offsets; odd remainders go right/bottom).
	var pos := l.safe.position + (l.safe.size - size) / 2
	l.game_rect = Rect2i(pos, size)
	l.left_bar = Rect2i(l.safe.position, Vector2i(maxi(0, pos.x - l.safe.position.x), l.safe.size.y))
	var right_x := pos.x + size.x
	l.right_bar = Rect2i(Vector2i(right_x, l.safe.position.y), Vector2i(maxi(0, l.safe.end.x - right_x), l.safe.size.y))
	return l

## Safe rect from UIKit-style insets given in points at a screen scale (e.g. @3x).
static func safe_from_insets_pt(window: Vector2i, left_pt: int, right_pt: int, top_pt: int, bottom_pt: int, screen_scale: int) -> Rect2i:
	var l := left_pt * screen_scale
	var r := right_pt * screen_scale
	var t := top_pt * screen_scale
	var b := bottom_pt * screen_scale
	return Rect2i(l, t, window.x - l - r, window.y - t - b)

class Layout:
	extends RefCounted
	var window := Vector2i.ZERO
	var safe := Rect2i()
	var scale := 1
	var fits := true
	var game_rect := Rect2i()
	var left_bar := Rect2i()
	var right_bar := Rect2i()

	## Window px -> 256x224 image px, or (-1,-1) if the point is outside the image.
	func image_pos(screen: Vector2) -> Vector2i:
		var p := Vector2i(screen)
		if not game_rect.has_point(p):
			return Vector2i(-1, -1)
		var q := p - game_rect.position
		return Vector2i(q.x / scale, q.y / scale)

	func _to_string() -> String:
		return "scale=x%d game=%s safe=%s bars L%s R%s fits=%s" % [scale, game_rect, safe, left_bar.size, right_bar.size, fits]
