## 32x32 tileable fog over full Mist cells only, 50% alpha, 1 px east every 16
## frames (Pass 11 §3 / bible 8dd1a6aa). Edge cells stay clear.
extends Node2D

var tex: Texture2D
var cores: Array = []   # Vector2i
var drift := 0          # pixels east
const FOG_ALPHA := 0.5
const FOG_PX := 32
const MT := 16

func configure(t: Texture2D, cells: Array) -> void:
	tex = t
	cores = cells.duplicate()
	queue_redraw()

func set_drift(px: int) -> void:
	drift = posmod(px, FOG_PX)
	queue_redraw()

func _draw() -> void:
	if tex == null:
		return
	var modulate_c := Color(1, 1, 1, FOG_ALPHA)
	for c in cores:
		var dest := Rect2(c.x * MT, c.y * MT, MT, MT)
		_blit_wrapped(dest, drift, 0, modulate_c)

func _blit_wrapped(dest: Rect2, ox: int, oy: int, col: Color) -> void:
	var sx := posmod(ox, FOG_PX)
	var sy := posmod(oy, FOG_PX)
	# dest is 16x16; the 32x32 source may wrap on the east edge.
	var w1 := mini(MT, FOG_PX - sx)
	var h1 := mini(MT, FOG_PX - sy)
	draw_texture_rect_region(tex, Rect2(dest.position, Vector2(w1, h1)), Rect2(sx, sy, w1, h1), col)
	if w1 < MT:
		draw_texture_rect_region(tex, Rect2(dest.position + Vector2(w1, 0), Vector2(MT - w1, h1)),
			Rect2(0, sy, MT - w1, h1), col)
	if h1 < MT:
		draw_texture_rect_region(tex, Rect2(dest.position + Vector2(0, h1), Vector2(w1, MT - h1)),
			Rect2(sx, 0, w1, MT - h1), col)
	if w1 < MT and h1 < MT:
		draw_texture_rect_region(tex, Rect2(dest.position + Vector2(w1, h1), Vector2(MT - w1, MT - h1)),
			Rect2(0, 0, MT - w1, MT - h1), col)
