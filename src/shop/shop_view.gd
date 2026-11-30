## M1-13 buy list inside the 256x224 image. The ruled layout is the side-bar column
## (CC-01, docs/ui/spec/shop.md); this in-image copy is for pad/keyboard play and is
## PLACEHOLDER: it reuses the field 28x3 box with the battle command x (cursor 16, text 24)
## and BoxLayout line tops for DRAUGHT / BITTERS / LEAVE. GELD is drawn only where it is
## ruled: the top of the opposite device bar (TouchLayer), never inside the image.
class_name ShopView
extends Node2D

const BG := Color(0.05, 0.05, 0.2)
const WHITE := Color(1, 1, 1)
const TEXT_X := 24     # PLACEHOLDER (battle command column x)
const CURSOR_X := 16   # PLACEHOLDER

var model: ShopModel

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
