## Placeholder M1-17 battle screen for the first playable. Draws BattleModel state: backdrop by
## formation map (data/battle/battle_backdrops.csv; Warden = Tamar well at dusk rev 4, PLACEHOLDER
## until 4b; flat mid-value gray box where a map has none), the Bell Warden v3 strip by anim.json
## state (idle loop, tell while glowing), battle Edric rev 4 by state (idle / hit / victory / ko),
## HP numbers and the command list (FIGHT / ITEM / RUN, greyed per C3/C4).
## Both backdrop layers are child Sprite2Ds at z -2 (far) / -1 (near): behind every sprite and the UI.
## Party sprites anchor by the R3 frame's top-left corner (208, y), never by a pivot at (208, y);
## a frame-local pivot (12,31) lands at (220, y+31) (UI/UX M1-07 note).
## Input comes only from GameInput actions and pointer_select (touch rows). Presentation pacing
## (ACTION_SHOW_FRAMES) is PLACEHOLDER and never changes the model (A-03).
class_name BattleView
extends Node2D

signal finished(result: int)

const WARDEN_TEX := "res://assets/art/sprites/battle/bell_warden.png"
const WARDEN_ANIM := "res://assets/art/sprites/battle/bell_warden.anim.json"
const BACKDROPS := "res://data/battle/battle_backdrops.csv"
const PARTY_POS := "res://data/ui/battle_party_positions.csv"
const PARTY_FRAME := Vector2i(24, 32)   # Pass 11 §3 battle party frame (data/art/sprite_sizes.csv)
const EDRIC_TEX := "res://assets/art/sprites/battle/edric.png"
const EDRIC_ANIM := "res://assets/art/sprites/battle/edric.anim.json"
const BOX := Color(0.05, 0.05, 0.2)
const GREY := Color(0.5, 0.5, 0.5)

var model: BattleModel
var cursor := 0
var _show := 0           # frames left showing the last round's numbers
var _done := false
var _select := -1
var touch: Node          # optional TouchLayer (MENU mode rows)
var _anim: Dictionary = {}
var _anim_state := "idle"
var _anim_i := 0
var _anim_t := 0
var _warden_tex: Texture2D   # held: a texture loaded inside _draw() is freed before it renders
var _edric_tex: Texture2D
var far_layer: Sprite2D
var near_layer: Sprite2D
var _edric: Dictionary = {}
var _e_state := "idle"
var _e_i := 0
var _e_t := 0

## Frame rect of party slot n (1..4): top-left from R3 (battle_party_positions.csv), 24x32.
static func party_rect(slot: int) -> Rect2i:
	var k := str(slot)
	return Rect2i(Vector2i(DataTables.int_of(PARTY_POS, k, "x"), DataTables.int_of(PARTY_POS, k, "y")), PARTY_FRAME)

## Where a sprite with a frame-local pivot is placed so its rect equals the slot frame.
static func pivot_position(slot: int, pivot: Vector2i) -> Vector2i:
	return party_rect(slot).position + pivot

## Backdrop paths for a formation's map, or [] for the flat gray-box placeholder.
static func backdrop_for(formation: String) -> Array:
	var m := String(DataTables.row("res://data/stats/formations.csv", formation).get("map", ""))
	var row := DataTables.row(BACKDROPS, m)
	if row.is_empty() or String(row.get("far", "")) == "":
		return []
	return [String(row.far), String(row.near)]

func setup(m: BattleModel) -> void:
	model = m
	if FileAccess.file_exists(WARDEN_ANIM):
		_anim = JSON.parse_string(FileAccess.get_file_as_string(WARDEN_ANIM))
	if ResourceLoader.exists(WARDEN_TEX):
		_warden_tex = load(WARDEN_TEX)
	if ResourceLoader.exists(EDRIC_TEX):
		_edric_tex = load(EDRIC_TEX)
	if FileAccess.file_exists(EDRIC_ANIM):
		_edric = JSON.parse_string(FileAccess.get_file_as_string(EDRIC_ANIM))
	var bd := backdrop_for(m.formation)
	if bd.size() == 2:
		far_layer = _layer("BackdropFar", bd[0], -2)
		near_layer = _layer("BackdropNear", bd[1], -1)

func _layer(n: String, path: String, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = n
	sp.texture = load(path)
	sp.centered = false
	sp.z_index = z            # relative to this node (z 0): drawn before its sprites and UI
	add_child(sp)
	return sp

## Screen rect battle Edric is drawn into: exactly the R3 frame of slot 1 (corner-anchored).
func edric_rect() -> Rect2i:
	var fs := Vector2i(_edric.frame_size[0], _edric.frame_size[1]) if not _edric.is_empty() else PARTY_FRAME
	return Rect2i(party_rect(1).position, fs)

func edric_state() -> String:
	if model.result == BattleModel.Result.WIN:
		return "victory"
	if model.result == BattleModel.Result.LOSE or int(model.party.hp) <= 0:
		return "ko"
	if _show > 0 and model.log.any(func(e): return e.who != "EDRIC" and e.what == "hit"):
		return "hit"
	return "idle"

func edric_frame() -> int:
	return int(_edric.states[_e_state].frames[_e_i]) if not _edric.is_empty() else 0

func _tick_edric() -> void:
	if _edric.is_empty():
		return
	var want := edric_state()
	if want != _e_state:
		_e_state = want; _e_i = 0; _e_t = 0
	var st: Dictionary = _edric.states[_e_state]
	_e_t += 1
	if _e_t >= int(st.ticks[_e_i]):
		_e_t = 0
		if bool(st.loop) or _e_i < st.frames.size() - 1:
			_e_i = (_e_i + 1) % st.frames.size()
	var gi := get_node_or_null("/root/GameInput")
	if gi:
		gi.pointer_select.connect(func(i: int) -> void: _select = i)
	_sync_touch()
	queue_redraw()

func labels() -> PackedStringArray:
	var out := PackedStringArray()
	for c in model.commands():
		out.append(String(c.id))
	return out

func _sync_touch() -> void:
	if touch and touch.has_method("set_items"):
		touch.set_items(labels(), cursor)

func _tick_anim() -> void:
	if _anim.is_empty():
		return
	var want := "tell" if model.enemy.glowing else "idle"
	if want != _anim_state:
		_anim_state = want; _anim_i = 0; _anim_t = 0
	var st: Dictionary = _anim.states[_anim_state]
	_anim_t += 1
	if _anim_t >= int(st.ticks[_anim_i]):
		_anim_t = 0
		_anim_i = (_anim_i + 1) % st.frames.size()

func enemy_frame() -> int:
	if _anim.is_empty():
		return 0
	return int(_anim.states[_anim_state].frames[_anim_i])

func _physics_process(_d: float) -> void:
	if model == null:
		return
	_tick_edric()
	if _done:
		queue_redraw()
		return
	_tick_anim()
	if _show > 0:
		_show -= 1
		if _show == 0 and model.result != BattleModel.Result.NONE:
			_done = true
			finished.emit(model.result)
		queue_redraw()
		return
	var gi := get_node_or_null("/root/GameInput")
	if gi == null:
		return
	var cmds := model.commands()
	var pick := -1
	if _select >= 0:
		if _select == cursor:
			pick = cursor              # second tap on the highlighted row = CONFIRM
		cursor = clampi(_select, 0, cmds.size() - 1)
		_select = -1
		_sync_touch()
	if gi.pressed(&"down"):
		cursor = (cursor + 1) % cmds.size()
		_sync_touch()
	elif gi.pressed(&"up"):
		cursor = (cursor + cmds.size() - 1) % cmds.size()
		_sync_touch()
	elif gi.pressed(&"confirm"):
		pick = cursor
	if pick >= 0 and cmds[pick].enabled:
		model.play_round(String(cmds[pick].id))
		_show = BattleModel.r("ACTION_SHOW_FRAMES")
		cursor = 0
		_sync_touch()
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	if far_layer == null:
		var g := BattleModel.r("BACKDROP_GRAY_VALUE") / 255.0   # flat mid-value gray box (PLACEHOLDER)
		draw_rect(Rect2(0, 0, 256, 224), Color(g, g, g))
	var ep := Vector2(BattleModel.r("ENEMY_X"), BattleModel.r("ENEMY_Y"))
	if _warden_tex and not _anim.is_empty():
		var fs := Vector2(_anim.frame_size[0], _anim.frame_size[1])
		draw_texture_rect_region(_warden_tex, Rect2(ep, fs), Rect2(Vector2(fs.x * enemy_frame(), 0), fs))
	else:
		draw_rect(Rect2(ep, Vector2(64, 64)), GREY)
	var pr := edric_rect()
	var pp := Vector2(pr.position)
	if _edric_tex and not _edric.is_empty():
		draw_texture_rect_region(_edric_tex, Rect2(pr), Rect2(Vector2(pr.size.x * edric_frame(), 0), Vector2(pr.size)))
	else:
		draw_rect(Rect2(pr), GREY)                 # gray-box fallback in the R3 frame
	for e in model.log:
		var v := int(e.value)
		if e.what == "hit" and v > 0:
			var at := ep + Vector2(24, 24) if e.who == "EDRIC" else pp + Vector2(0, 12)
			DevFont.draw(self, Vector2i(at), str(v))
		elif e.what == "heal":
			DevFont.draw(self, Vector2i(pp + Vector2(0, 12)), "+" + str(v))
		elif e.what == "miss":
			DevFont.draw(self, Vector2i((ep + Vector2(16, 24)) if e.who == "EDRIC" else (pp + Vector2(-8, 12))), "MISS")
	draw_rect(BoxLayout.BOX, BOX)
	draw_rect(Rect2(BoxLayout.BOX.position + Vector2i(2, 2), BoxLayout.BOX.size - Vector2i(4, 4)), Color.WHITE, false, 2.0)
	var cmds := model.commands()
	for i in cmds.size():
		var y := BoxLayout.LINE_TOPS[0] + i * 12 if i < 3 else BoxLayout.LINE_TOPS[2]
		DevFont.draw(self, Vector2i(24, y), String(cmds[i].id), Color.WHITE if cmds[i].enabled else GREY)
		if i == cursor and _show == 0:
			DevFont.draw(self, Vector2i(16, y), ">")
	var hp := "%s %d/%d" % [String(model.party.id), int(model.party.hp), int(model.party.max_hp)]
	DevFont.draw(self, Vector2i(120, BoxLayout.LINE_TOPS[0]), hp)
	DevFont.draw(self, Vector2i(120, BoxLayout.LINE_TOPS[1]), MenuFormat.item_row("DRAUGHT", model.draughts))
