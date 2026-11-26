## Dev naming screen (Pass 7 §7 scene 1). Grid layout is a dev proposal; the UI/UX Lead owns
## the final screen. Every cell is a tap target via `cell_rect()` (game px).
class_name NamingView
extends Node2D

const ORIGIN := Vector2i(24, 56)
const PITCH := Vector2i(13, 12)

var model: NamingModel

static func cell_rect(i: int) -> Rect2i:
	var g := TextFit.FONT_CHARSET.length()
	if i >= g:   # command row under the grid: BACK, END
		var gy := int(ceil(float(g) / NamingModel.COLS)) * PITCH.y + 8
		return Rect2i(ORIGIN + Vector2i(96 + (i - g) * 64, gy), Vector2i(48, 11))
	return Rect2i(ORIGIN + Vector2i((i % NamingModel.COLS) * PITCH.x, (i / NamingModel.COLS) * PITCH.y), Vector2i(PITCH.x - 1, PITCH.y - 1))

static func cell_at(p: Vector2i, count: int) -> int:
	for i in count:
		if cell_rect(i).has_point(p):
			return i
	return -1

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	draw_rect(Rect2(0, 0, 256, 224), Color(0.05, 0.05, 0.2))
	DevFont.draw(self, Vector2i(24, 24), "NAME:")
	var shown := model.name
	for i in NamingModel.max_len() - shown.length():
		shown += "_"
	DevFont.draw(self, Vector2i(72, 24), shown)
	for i in model.cells.size():
		var r := cell_rect(i)
		var label := model.cells[i]
		if i == model.cursor:
			draw_rect(r, Color(0.3, 0.3, 0.6))
		DevFont.draw(self, r.position + Vector2i(2, 2), label)

