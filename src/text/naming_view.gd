## Naming screen (M1-07 / QC-012). Geometry from docs/ui/spec/naming.md (SL approved
## 455fb3cc): 6×5 grid, 33×33 cells, 6 px gaps, origin (14,31). BACK/END/page
## toggle are side-column targets, not grid cells. Navy/white PLACEHOLDER art
## until the M1-34 naming skin. Top strip is art-only on phones; PC can tap the
## tabs and END marker as secondary targets.
class_name NamingView
extends Node2D

const COLS := 6
const ORIGIN := Vector2i(14, 31)
const CELL := Vector2i(33, 33)
const PITCH := Vector2i(39, 39)   # 33 + 6 gap
const TAB_ABC := Rect2i(8, 3, 28, 24)
const TAB_ABC_LOWER := Rect2i(40, 3, 28, 24)
const PREVIEW := Rect2i(88, 3, 80, 24)
const STRIP_END := Rect2i(204, 3, 44, 24)
const NAVY := Color(0.05, 0.05, 0.2)
const WHITE := Color(1, 1, 1)

var model: NamingModel

static func cell_rect(i: int) -> Rect2i:
	return Rect2i(ORIGIN + Vector2i((i % COLS) * PITCH.x, (i / COLS) * PITCH.y), CELL)

static func cell_at(p: Vector2i, count: int) -> int:   # count = glyphs on the current page (26 or 29)
	for i in count:
		if cell_rect(i).has_point(p):
			return i
	return -1   # gaps and empty slots are dead: no action

## In-image tabs and END marker: art only on phones; secondary targets on PC.
static func strip_at(p: Vector2i, phone: bool) -> String:
	if phone:
		return ""
	if TAB_ABC.has_point(p):
		return NamingModel.LABEL_ABC
	if TAB_ABC_LOWER.has_point(p):
		return NamingModel.LABEL_ABC_LOWER
	if STRIP_END.has_point(p):
		return NamingModel.CMD_END
	return ""

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	draw_rect(Rect2(0, 0, 256, 224), NAVY)
	# Top strip (art).
	_tab(TAB_ABC, NamingModel.LABEL_ABC, model.page == 1)
	_tab(TAB_ABC_LOWER, NamingModel.LABEL_ABC_LOWER, model.page == 2)
	draw_rect(PREVIEW, NAVY)
	draw_rect(Rect2(PREVIEW), WHITE, false, 1.0)
	var shown := model.name
	for i in NamingModel.max_len():
		var gx := 100 + 12 * i
		var ch := shown.substr(i, 1) if i < shown.length() else ""
		if ch != "":
			DevFont.draw(self, Vector2i(gx, 11), ch, WHITE)
		draw_rect(Rect2(gx, 21, 8, 1), WHITE if (i == shown.length() and shown.length() < NamingModel.max_len()) else Color(1, 1, 1, 0.35))
	var end_on := model.on_end
	draw_rect(STRIP_END, Color(0.3, 0.3, 0.6) if end_on else NAVY)
	draw_rect(Rect2(STRIP_END), WHITE, false, 1.0)
	DevFont.draw(self, STRIP_END.position + Vector2i(6, 8), NamingModel.CMD_END, WHITE)
	for i in model.cells.size():
		var r := cell_rect(i)
		if not model.on_end and i == model.cursor:
			draw_rect(r, Color(0.3, 0.3, 0.6))
		else:
			draw_rect(r, NAVY)
		draw_rect(Rect2(r), WHITE, false, 1.0)
		DevFont.draw(self, r.position + Vector2i(12, 12), model.cells[i], WHITE)

func _tab(r: Rect2i, label: String, on: bool) -> void:
	draw_rect(r, Color(0.3, 0.3, 0.6) if on else NAVY)
	draw_rect(Rect2(r), WHITE, false, 1.0)
	DevFont.draw(self, r.position + Vector2i(2, 8), label, WHITE)
