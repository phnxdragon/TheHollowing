## Full-screen black fade for the fight-1 soft loss (SG-10 / L4420).
extends Node2D

var alpha := 0.0:
	set(v):
		alpha = clampf(v, 0.0, 1.0)
		queue_redraw()

func _ready() -> void:
	z_index = 128
	z_as_relative = false

func _draw() -> void:
	draw_rect(Rect2(0, 0, 256, 224), Color(0, 0, 0, alpha))
