## M1-13 buy list inside the 256x224 image. The ruled layout is the side-bar column
## (CC-01, docs/ui/spec/shop.md); this in-image copy is for pad/keyboard play and is
## PLACEHOLDER: it reuses the field 28x3 box with the battle command x (cursor 16, text 24)
## and BoxLayout line tops for DRAUGHT / BITTERS / LEAVE. QC-029 / SG-15: the GELD counter
## uses the same content on every device. With a touch bar it stays on the opposite bar
## (TouchLayer). With no touch bar it is drawn top-right inside the 256×224 frame at
## SHOP_GELD_INSET (8 px, PLACEHOLDER, UI/UX to confirm).
class_name ShopView
extends Node2D

const BG := Color(0.05, 0.05, 0.2)
const WHITE := Color(1, 1, 1)
const TEXT_X := 24     # PLACEHOLDER (battle command column x)
const CURSOR_X := 16   # PLACEHOLDER

var model: ShopModel
## True on key/pad (no side-bar GELD). PlaySession sets this; touch devices keep it false.
var show_frame_geld := false

## SG-15 inset from the frame edges (PLACEHOLDER).
static func geld_inset() -> int:
	return int(MenuFormat.rule("SHOP_GELD_INSET"))

## Positions for the in-frame GELD counter: both lines right-aligned to (256 - inset),
## line 1 at y = inset, line 2 one 8×8 row below. Same content as ShopModel.geld_lines.
static func frame_geld_layout(amount: int) -> Dictionary:
	var inset := geld_inset()
	var lines := ShopModel.geld_lines(amount)
	var right := IntegerScaler.BASE.x - inset
	return {
		"lines": lines,
		"inset": inset,
		"right": right,
		"geld_pos": Vector2i(right - 8 * lines[0].length(), inset),
		"amount_pos": Vector2i(right - 8 * lines[1].length(), inset + 8),
	}

## Rows drawn in the image: selectable rows only, top to bottom.
func lines() -> Array:
	var out := []
	if model == null:
		return out
	var labels := model.labels()
	var li := 0
	for i in labels.size():
		if not model.selectable(i):
			continue
		out.append({"row": i, "text": labels[i], "y": BoxLayout.LINE_TOPS[mini(li, BoxLayout.LINE_TOPS.size() - 1)],
			"cursor": i == model.cursor})
		li += 1
	return out

func _physics_process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if model == null or not visible:
		return
	var box := BoxLayout.BOX
	draw_rect(box, BG)
	draw_rect(Rect2(box.position + Vector2i(2, 2), box.size - Vector2i(4, 4)), WHITE, false, 2.0)
	for l in lines():
		DevFont.draw(self, Vector2i(TEXT_X, int(l.y)), String(l.text))
		if l.cursor:
			DevFont.draw(self, Vector2i(CURSOR_X, int(l.y)), ">")
	if show_frame_geld:
		var g := frame_geld_layout(int(model.geld))
		DevFont.draw(self, g["geld_pos"], String(g["lines"][0]))
		DevFont.draw(self, g["amount_pos"], String(g["lines"][1]))
