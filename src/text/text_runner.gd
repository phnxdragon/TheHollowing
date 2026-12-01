## Live wrapper: feeds abstract actions from GameInput into a TextBoxModel once per physics
## tick (60 Hz) and shows it through a TextBoxView. Modal (Pass 11 §6 R4): while a run is
## active, `is_modal()` is true and field/battle code must not read input.
class_name TextRunner
extends Node

signal finished(choices: Dictionary)
signal box_shown(key: String)

var model: TextBoxModel
var view: TextBoxView
var _select := -1

func _ready() -> void:
	view = TextBoxView.new()
	# QC-011: later world siblings (naming, field, battle) would draw over the box
	# at z_index 0. Keep the view in front of the 256x224 image.
	view.z_index = 1
	add_child(view)
	var gi := get_node_or_null("/root/GameInput")
	if gi:
		gi.pointer_select.connect(func(i: int) -> void: _select = i)

func play(rows: Array, hero: String) -> void:
	var gi := get_node_or_null("/root/GameInput")
	var kind := func() -> StringName: return gi.input_kind if gi else &"press"
	model = TextBoxModel.new(rows, hero, kind, gi.confirm_glyph() if gi else "A")
	view.model = model
	model.box_shown.connect(func(k: String) -> void: box_shown.emit(k))
	model.start()

func is_modal() -> bool:
	return model != null and model.active()

func _physics_process(_d: float) -> void:
	if not is_modal():
		return
	var gi := get_node_or_null("/root/GameInput")
	if gi == null:
		return
	var act := {
		"confirm": gi.pressed(&"confirm"),
		"cancel": gi.pressed(&"cancel"),
		"cancel_held": gi.held(&"cancel"),
		"left": gi.pressed(&"left"), "right": gi.pressed(&"right"),
		"up": gi.pressed(&"up"), "down": gi.pressed(&"down"),
	}
	if _select >= 0:
		act["select"] = _select
		_select = -1
	if not model.tick(act):
		finished.emit(model.choices)
