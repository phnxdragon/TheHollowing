## Custom whole-number display (Pass 11 §2, CC-01). Replaces Godot's viewport stretch:
## the game renders into a 256x224 SubViewport ("World"), drawn nearest-neighbour at the
## IntegerScaler scale, centred in the live safe area. Letterbox/pillarbox fills the
## rest (dark, tinted per region later). LeftBar/RightBar are native-resolution
## Controls for the touch UI (§6); they never overlap the image.
class_name GameDisplay
extends Control

signal layout_changed(layout: IntegerScaler.Layout)

@export var letterbox_color := Color(0.03, 0.03, 0.05)  # region tint hook (§2)

var layout: IntegerScaler.Layout
var world: SubViewport
var screen: TextureRect
var left_bar: Control
var right_bar: Control
var _letterbox: ColorRect
## Test/debug override: force window size + safe rect (e.g. phone simulation on PC).
var override_window := Vector2i.ZERO
var override_safe := Rect2i()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	world = get_node("World") as SubViewport
	world.size = IntegerScaler.BASE
	world.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.snap_2d_transforms_to_pixel = true
	world.snap_2d_vertices_to_pixel = true
	_letterbox = ColorRect.new()
	_letterbox.name = "Letterbox"
	_letterbox.color = letterbox_color
	_letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox)
	move_child(_letterbox, 0)
	screen = TextureRect.new()
	screen.name = "Screen"
	screen.texture = world.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	left_bar = _bar("LeftBar")
	right_bar = _bar("RightBar")
	get_window().size_changed.connect(relayout)
	relayout()

func _bar(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

## Live safe area in window px. Mobile: DisplayServer safe area (device px); PC: full window.
func current_safe_rect(win: Vector2i) -> Rect2i:
	if override_safe.has_area():
		return override_safe
	if OS.has_feature("mobile"):
		var s := DisplayServer.get_display_safe_area()
		var wpos := get_window().position
		return Rect2i(s.position - wpos, s.size)
	return Rect2i(Vector2i.ZERO, win)

## px per pt (iOS @3x -> 3). PC -> 1.
func pt_scale() -> float:
	var s := DisplayServer.screen_get_scale()
	return s if s > 0.0 else 1.0

func relayout() -> void:
	var win := override_window if override_window != Vector2i.ZERO else get_window().size
	layout = IntegerScaler.compute(win, current_safe_rect(win))
	_letterbox.position = Vector2.ZERO
	_letterbox.size = Vector2(win)
	screen.position = Vector2(layout.game_rect.position)
	screen.size = Vector2(layout.game_rect.size)
	left_bar.position = Vector2(layout.left_bar.position)
	left_bar.size = Vector2(layout.left_bar.size)
	right_bar.position = Vector2(layout.right_bar.position)
	right_bar.size = Vector2(layout.right_bar.size)
	layout_changed.emit(layout)
