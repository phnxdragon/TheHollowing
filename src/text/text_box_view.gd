## Draws a TextBoxModel at the locked Pass 11 §4 layout inside the 256x224 world.
## White border set and Oru's broken border are PLACEHOLDER art until the pixel-art
## bot delivers them. Party portraits (M1-06, SL PASS 11:14 PT) draw in the 40x48
## window; speakers with no sheet still use the gray-box PLACEHOLDER. Battle boxes
## never set portrait, so this path is field-only (L4368).
class_name TextBoxView
extends Node2D

const BG := Color(0.05, 0.05, 0.2)          # dev colour
const WHITE := Color(1, 1, 1)
const FOG := Color(0.55, 0.55, 0.6)
const PORTRAIT_DIR := "res://assets/art/portraits/"

var model: TextBoxModel
var _blink := 0
var _portrait_id := ""
var _portrait_tex: Texture2D   # held: a texture loaded inside _draw() is freed before it renders

func _physics_process(_d: float) -> void:
	_blink += 1
	queue_redraw()

func portrait_path(id: String) -> String:
	if id == "":
		return ""
	return PORTRAIT_DIR + id.to_lower() + ".png"

func portrait_texture(id: String) -> Texture2D:
	if id != _portrait_id:
		_portrait_id = id
		_portrait_tex = null
		var p := portrait_path(id)
		if p != "" and ResourceLoader.exists(p):
			_portrait_tex = load(p)
	return _portrait_tex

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
		var tex := portrait_texture(String(ch.portrait_id))
		if tex:
			draw_texture_rect(tex, Rect2(BoxLayout.PORTRAIT_ART), false)
		else:
			# PLACEHOLDER 40x48 gray box (Pass 7 / L633) when no sheet is imported.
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
		DevFont.draw(self, choice_cursor_pos(ls, model.choice_cursor), ">")
	if model.prompt_visible() and (_blink / 16) % 2 == 0:
		DevFont.draw(self, BoxLayout.PROMPT.position, "v")  # PLACEHOLDER for the ▼ UI tile


## '>' sits one glyph to the left of YES or NO on the last line (QC-032).
static func choice_cursor_pos(lines: PackedStringArray, cursor: int) -> Vector2i:
	var i := mini(lines.size(), 3) - 1
	var line := lines[i] if i >= 0 else ""
	var col := choice_word_col(line, cursor)
	return Vector2i(BoxLayout.TEXT.position.x + col * BoxLayout.GLYPH - BoxLayout.GLYPH, BoxLayout.LINE_TOPS[maxi(i, 0)])

## Column of the selected YES/NO word in `line`. NO is searched after YES so a
## leading "YES" does not hide it.
static func choice_word_col(line: String, cursor: int) -> int:
	var yes := line.find("YES")
	var no := line.find("NO", yes + 3 if yes >= 0 else 0)
	var col := yes if cursor == 0 else no
	if col < 0:
		col = 0 if cursor == 0 else 6  # "YES / NO" fallback
	return col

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
