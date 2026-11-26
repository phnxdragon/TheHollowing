## Draws a TextBoxModel at the locked Pass 11 §4 layout inside the 256x224 world.
## Dev chrome only: the white border set, Oru's broken border and portraits are PLACEHOLDER art
## until the pixel-art bot delivers them.
class_name TextBoxView
extends Node2D

const BG := Color(0.05, 0.05, 0.2)          # dev colour
const WHITE := Color(1, 1, 1)
const FOG := Color(0.55, 0.55, 0.6)

var model: TextBoxModel
var _blink := 0

func _physics_process(_d: float) -> void:
	_blink += 1
	queue_redraw()

func _draw() -> void:
	if model == null or not model.active():
		return
	var ch := model.chrome()
	if ch.hold:
		return                              # a hold box draws nothing: the scene plays
	var box := BoxLayout.BOX
	draw_rect(box, BG)
	if ch.border == "broken":
		_broken_border(box)
	else:
		draw_rect(Rect2(box.position + Vector2i(2, 2), box.size - Vector2i(4, 4)), WHITE, false, 2.0)
	if ch.portrait:
		var w := BoxLayout.PORTRAIT_WIN
		draw_rect(w, BG)
		draw_rect(Rect2(w.position + Vector2i(2, 2), w.size - Vector2i(4, 4)), WHITE, false, 2.0)
		# PLACEHOLDER 40x48 gray box (Pass 7 / L633) until M1-06 portraits land.
		draw_rect(BoxLayout.PORTRAIT_ART, Color(0.45, 0.45, 0.48))
		DevFont.draw(self, BoxLayout.PORTRAIT_ART.position + Vector2i(4, 20), String(ch.portrait_id).substr(0, 4))
	if ch.tag != "":
		var tr := BoxLayout.tag_rect(ch.tag.length(), ch.portrait)
		draw_rect(tr, BG)
		DevFont.draw(self, tr.position, ch.tag)
	var ls := model.lines()
	for i in mini(ls.size(), 3):
		DevFont.draw(self, Vector2i(BoxLayout.TEXT.position.x, BoxLayout.LINE_TOPS[i]), ls[i])
	if model.phase == TextBoxModel.Phase.CHOICE:
		var yn := Vector2i(BoxLayout.TEXT.position.x - 8 + (0 if model.choice_cursor == 0 else 48), BoxLayout.LINE_TOPS[mini(ls.size(), 3) - 1])
		DevFont.draw(self, yn, ">")
	if model.prompt_visible() and (_blink / 16) % 2 == 0:
		DevFont.draw(self, BoxLayout.PROMPT.position, "v")  # PLACEHOLDER for the ▼ UI tile

func _broken_border(box: Rect2i) -> void:
	# Fog-dither frame with gaps (Pass 7 §4). PLACEHOLDER pattern.
	for x in range(box.position.x, box.end.x, 2):
		if (x / 8) % 5 == 3:
			continue
		draw_rect(Rect2(x + (0 if (x / 2) % 2 == 0 else 1), box.position.y + 2, 1, 1), FOG)
		draw_rect(Rect2(x, box.end.y - 3, 1, 1), FOG)
	for y in range(box.position.y, box.end.y, 2):
		if (y / 8) % 4 == 2:
			continue
		draw_rect(Rect2(box.position.x + 2, y, 1, 1), FOG)
		draw_rect(Rect2(box.end.x - 3, y + 1, 1, 1), FOG)
