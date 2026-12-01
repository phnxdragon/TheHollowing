## Placeholder M1-17 battle screen for the first playable. Draws BattleModel state: backdrop by
## formation map (data/battle/battle_backdrops.csv; Warden = Tamar well at dusk rev 4c, cleared
## final; flat mid-value gray box where a map has none), the Bell Warden v3 strip by anim.json
## state (idle loop, tell while glowing), battle Edric rev 4 by state (idle / hit / victory / ko),
## HP numbers and the command list (FIGHT / ITEM / RUN, greyed per C3/C4).
## Both backdrop layers are child Sprite2Ds at z -2 (far) / -1 (near): behind every sprite and the UI.
## Party sprites anchor by the R3 frame's top-left corner (208, y), never by a pivot at (208, y);
## a frame-local pivot (12,31) lands at (220, y+31) (UI/UX M1-07 note).
## Input comes only from GameInput actions and pointer_select (touch rows). Presentation pacing
## (ACTION_SHOW_FRAMES) is PLACEHOLDER and never changes the model (A-03).
## Messages (BattleText, L4362 (2), G-01): each log entry shows its 2-line box for
## ACTION_SHOW_FRAMES with its number/MISS pop. The box is data (G-04): (8,8) 144x32
## PLACEHOLDER, never covering a party sprite or pop. Enemy top-left + tap rect come from
## data/battle/formation_slots.csv (Warden (48,64), 64x64, no padding; L4362 (7), L4363).
## The Warden hit rect is live only in the enemy target step (QC-002, UI/UX).
## FIGHT/ITEM take a target step (QC-001). Result screen (PlaySession drives pacing):
## result_boxes (VICTORY, XP/GELD) and the game-over menu (result_menu, shown once its
## input gate opens; tap targets are the side-bar rows, G-02).
class_name BattleView
extends Node2D

signal finished(result: int)
signal need_tutorial(beat: String)

const WARDEN_TEX := "res://assets/art/sprites/battle/bell_warden.png"
const WARDEN_ANIM := "res://assets/art/sprites/battle/bell_warden.anim.json"
const BACKDROPS := "res://data/battle/battle_backdrops.csv"
const SLOTS := "res://data/battle/formation_slots.csv"
const PARTY_POS := "res://data/ui/battle_party_positions.csv"
const PARTY_FRAME := Vector2i(24, 32)   # Pass 11 §3 battle party frame (data/art/sprite_sizes.csv)
## QC-008 / 12:10 PT (docs/ui/spec/battle.md): small-enemy tap frame is the CSV slot
## plus 2 px each side; brackets sit 1 px outside that. Boss (>= 64) is unpadded (QC-002).
## Party-pad tap frame is the R3 33×33 at (204, 7). Rev b cursor art is a later import.
const ENEMY_TAP_PAD := 2
const CURSOR_OUTSET := 1
const PARTY_TAP_FRAME := Rect2i(204, 7, 33, 33)
const BOSS_TAP_MIN := 64
const EDRIC_TEX := "res://assets/art/sprites/battle/edric.png"
const EDRIC_ANIM := "res://assets/art/sprites/battle/edric.anim.json"
const BOX := Color(0.05, 0.05, 0.2)
const GREY := Color(0.5, 0.5, 0.5)
## PLACEHOLDER 8 px pitch for a 5-row command / SPELL list. BoxLayout.LINE_TOPS is
## the locked 3-line dialogue layout; the bible and battle.md have no in-image
## 5-command y values (QC-014).
const CMD_LINE_YS: Array[int] = [168, 176, 184, 192, 200]  # PLACEHOLDER
const CMD_TEXT_X := 24
## PLACEHOLDER: bible and UI docs give no x for the HP/DRAUGHT column and no gap (QC-024).
## An 8 px (1 glyph) gap after a 12-char C2 spell row at CMD_TEXT_X (ends at 120).
const HP_COL_X := 128
const HP_COL_GAP := 8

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
var _queue: Array = []        # log entries of the last round, shown one at a time
var _qi := 0
var hero := ""                # actor name for Edric (GameSave hero name), "" = data name
var result_boxes: Array = []  # result screen boxes (PackedStringArray each)
var result_box := -1          # index shown, -1 = none
var result_menu := PackedStringArray()
var result_menu_enabled: Array = []  # parallel to result_menu; default enabled
var result_menu_visible := false
var result_cursor := 0
const PHASE_COMMAND := &"command"
const PHASE_TARGET := &"target"
const PHASE_SPELL := &"spell"
var phase: StringName = PHASE_COMMAND
var pending_cmd := ""
var target_kind := ""          # "enemy" or "party"
var commands_locked := false  # R4: modal SYSTEM tutorial box is up
var ignore_input_frames := 0
var tutorial_flags: Dictionary = {}    # shared with PlaySession.event_flags when hooked
var spell_cursor := 0
var target_index := 0          # 0-based index into the current target list
var _image_tap := Vector2i(-1, -1)
const POP_PARTY := Vector2i(0, 12)
const POP_ENEMY := Vector2i(24, 24)
const POP_SIZE := Vector2i(32, 8)   # "MISS" or a 4-digit cap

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

## Top-left + size of a formation slot (enemy sprite rect and its tap target).
static func enemy_rect(formation: String, slot: int = 1) -> Rect2i:
	for r in CsvTable.load_file(SLOTS).rows:
		if r["formation"] == formation and int(r["slot"]) == slot:
			return Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"]))
	push_error("no formation_slots row for %s slot %d (PLACEHOLDER gap)" % [formation, slot])
	return Rect2i()

## Battle message box (G-04, UI/UX confirmed): top-left + size from data, PLACEHOLDER.
static func message_box_rect() -> Rect2i:
	return Rect2i(BattleModel.r("MESSAGE_BOX_X"), BattleModel.r("MESSAGE_BOX_Y"),
		BattleModel.r("MESSAGE_BOX_W"), BattleModel.r("MESSAGE_BOX_H"))

static func pop_rect_party(slot: int) -> Rect2i:
	return Rect2i(party_rect(slot).position + POP_PARTY, POP_SIZE)

static func pop_rect_enemy(formation: String, slot: int = 1) -> Rect2i:
	return Rect2i(enemy_rect(formation, slot).position + POP_ENEMY, POP_SIZE)

## CI/data: the message box must not cover a party sprite or a pop, and every enemy
## formation slot starts at y >= ENEMY_Y_MIN (48).
static func layout_errors() -> PackedStringArray:
	var errs := PackedStringArray()
	var box := message_box_rect()
	for r in CsvTable.load_file(PARTY_POS).rows:
		var pr := party_rect(int(r["slot"]))
		if pr.intersects(box):
			errs.append("message box %s covers party slot %s %s" % [box, r["slot"], pr])
		var pop := pop_rect_party(int(r["slot"]))
		if pop.intersects(box):
			errs.append("message box %s covers party pop at slot %s %s" % [box, r["slot"], pop])
	var ymin := BattleModel.r("ENEMY_Y_MIN")
	for r in CsvTable.load_file(SLOTS).rows:
		if int(r["y"]) < ymin:
			errs.append("%s: formation y %d < %d" % [r["id"], int(r["y"]), ymin])
		var er := Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"]))
		if er.intersects(box):
			errs.append("message box %s covers enemy %s %s" % [box, r["id"], er])
		var pop := pop_rect_enemy(String(r["formation"]), int(r["slot"]))
		if pop.intersects(box):
			errs.append("message box %s covers enemy pop %s %s" % [box, r["id"], pop])
	return errs

## Tap frame for a formation slot: CSV slot + 2 px each side for small enemies;
## the full sprite, no padding, when width or height is >= 64 (QC-002 / QC-008).
static func enemy_tap_frame(formation: String, slot: int = 1) -> Rect2i:
	var er := enemy_rect(formation, slot)
	if er.size == Vector2i.ZERO:
		return er
	if er.size.x >= BOSS_TAP_MIN or er.size.y >= BOSS_TAP_MIN:
		return er
	return er.grow(ENEMY_TAP_PAD)

## 0-based enemy target under an image-space point, or -1. Hits use the tap frame
## (QC-008). KO'd frames stay untappable.
func enemy_index_at(pos: Vector2i) -> int:
	if model == null:
		return -1
	var i := 0
	for r in CsvTable.load_file(SLOTS).rows:
		if r["formation"] != model.formation:
			continue
		# KO'd frames are untappable (M1-07 / battle-targeting).
		if i < model.enemies.size() and int(model.enemies[i].hp) <= 0:
			i += 1
			continue
		var er := enemy_tap_frame(String(r["formation"]), int(r["slot"]))
		if er.has_point(pos):
			return i
		i += 1
	return -1

func enemy_target_count() -> int:
	var n := 0
	if model == null:
		return 0
	for r in CsvTable.load_file(SLOTS).rows:
		if r["formation"] == model.formation:
			n += 1
	return n

## QC-002 / UI/UX: the hit rect is live only during the enemy target step.
## Tap on the highlighted target = CONFIRM; tap on an unhighlighted target moves
## the highlight; anything else (wrong phase, miss) is ignored.
func apply_enemy_tap(index: int) -> StringName:
	if phase != PHASE_TARGET or target_kind != "enemy" or index < 0:
		return &"ignore"
	if model != null and (index >= model.enemies.size() or int(model.enemies[index].hp) <= 0):
		return &"ignore"
	if index == target_index:
		return &"confirm"
	target_index = index
	return &"highlight"

func in_enemy_target_step() -> bool:
	return phase == PHASE_TARGET and target_kind == "enemy"

## Current target's tap frame, or empty when not targeting. Brackets sit 1 px outside this.
func tap_frame_rect() -> Rect2i:
	if phase != PHASE_TARGET or model == null:
		return Rect2i()
	if target_kind == "enemy":
		if target_index < 0 or target_index >= model.enemies.size() or int(model.enemies[target_index].hp) <= 0:
			return Rect2i()
		return enemy_tap_frame(model.formation, target_index + 1)
	if target_kind == "party":
		return PARTY_TAP_FRAME
	return Rect2i()

## Bracket bounds: the innermost arm pixels of the rev b cursor in frame 'rest' sit 1 px
## outside the tap frame (QC-008; target_cursor.json anchor_rule).
func target_highlight_rect() -> Rect2i:
	var tap := tap_frame_rect()
	if tap.size == Vector2i.ZERO:
		return Rect2i()
	return tap.grow(CURSOR_OUTSET)

## QC-008 rev b cursor (assets/art/ui/target_cursor.png + .json): one 8x8 TL corner tile,
## engine-flipped for TR (h), BL (v), BR (h+v). Tile origins per the json anchor_rule:
## TL (fx-4, fy-4), TR (fx+fw-4, fy-4), BL (fx-4, fy+fh-4), BR (fx+fw-4, fy+fh-4).
const CURSOR_SHEET := "res://assets/art/ui/target_cursor.png"
const CURSOR_ANIM := "res://assets/art/ui/target_cursor.json"
var _cursor_tex: Texture2D
## Pre-flipped 8×8 ImageTextures generated at load (frame, corner). QC-027: a negative
## source region samples outside the 16×8 strip (TR on 'out', BL/BR on every frame).
var _cursor_frames: Dictionary = {}
## Calls actually issued by _draw_cursor, in order. Tests rasterize this log.
var _cursor_log: Array = []
var _cursor_anim: Dictionary = {}
var cursor_ticks := 0           # ticks since the current target frame appeared
var _cursor_key := ""

func cursor_anim() -> Dictionary:
	if _cursor_anim.is_empty() and FileAccess.file_exists(CURSOR_ANIM):
		_cursor_anim = JSON.parse_string(FileAccess.get_file_as_string(CURSOR_ANIM))
	return _cursor_anim

## Frame index (0 rest, 1 out) at `ticks` from the json targeting state (8/8 loop).
func cursor_frame(ticks: int = -1) -> int:
	var t := cursor_ticks if ticks < 0 else ticks
	var st: Dictionary = cursor_anim().get("states", {}).get("targeting", {})
	var frames: Array = st.get("frames", [0])
	var ticks_l: Array = st.get("ticks", [1])
	var total := 0
	for k in ticks_l:
		total += int(k)
	var r := t % maxi(1, total)
	for i in frames.size():
		if r < int(ticks_l[i]):
			return int(frames[i])
		r -= int(ticks_l[i])
	return int(frames[0])

## [{corner, pos: Vector2i, flip_h, flip_v}] for the current tap frame, or [].
func cursor_tiles() -> Array:
	var f := tap_frame_rect()
	if f.size == Vector2i.ZERO:
		return []
	var a := cursor_anim()
	var tile := int(a.get("frame_size", [8, 8])[0])
	var off := tile / 2   # innermost 'rest' arm pixel is at tile-4 = 3 -> 1 px outside
	var corners: Dictionary = a.get("corners", {})
	var pos := {
		"tl": Vector2i(f.position.x - off, f.position.y - off),
		"tr": Vector2i(f.end.x - off, f.position.y - off),
		"bl": Vector2i(f.position.x - off, f.end.y - off),
		"br": Vector2i(f.end.x - off, f.end.y - off),
	}
	var out := []
	for c in ["tl", "tr", "bl", "br"]:
		var fl: Dictionary = corners.get(c, {})
		out.append({"corner": c, "pos": pos[c], "flip_h": bool(fl.get("flip_h", false)), "flip_v": bool(fl.get("flip_v", false))})
	return out

func _tick_cursor() -> void:
	var f := tap_frame_rect()
	var key := "" if f.size == Vector2i.ZERO else "%s:%d:%s" % [target_kind, target_index, str(f)]
	if key != _cursor_key:
		_cursor_key = key
		cursor_ticks = 0
	elif key != "":
		cursor_ticks += 1

## Dest rects for the four brackets: always a positive 8×8 at the tile origin (QC-027).
func cursor_dest_rects() -> Dictionary:
	var n := int(cursor_anim().get("frame_size", [8, 8])[0])
	var out := {}
	for t in cursor_tiles():
		out[t.corner] = Rect2i(t.pos, Vector2i(n, n))
	return out

## Unflipped source region of the current (or given) animation frame in the 16×8 strip.
## Always a positive, in-bounds 8×8. Flips live in the pre-flipped frames, not here.
func cursor_src_rects(frame: int = -1) -> Dictionary:
	var n := int(cursor_anim().get("frame_size", [8, 8])[0])
	var f := cursor_frame() if frame < 0 else frame
	var src := Rect2(n * f, 0, n, n)
	var out := {}
	for t in cursor_tiles():
		out[t.corner] = src
	return out

## Build TR/BL/BR (and TL) tiles from the sheet at load. Art files are not modified.
func _ensure_cursor_frames() -> void:
	if not _cursor_frames.is_empty():
		return
	if _cursor_tex == null and ResourceLoader.exists(CURSOR_SHEET):
		_cursor_tex = load(CURSOR_SHEET)
	if _cursor_tex == null:
		return
	var sheet: Image = _cursor_tex.get_image()
	if sheet == null:
		var loaded := Image.new()
		if loaded.load(CURSOR_SHEET) != OK:
			return
		sheet = loaded
	if sheet.is_compressed():
		sheet.decompress()
	if sheet.get_format() != Image.FORMAT_RGBA8:
		sheet.convert(Image.FORMAT_RGBA8)
	var n := int(cursor_anim().get("frame_size", [8, 8])[0])
	var frames := int(cursor_anim().get("frame_count", 2))
	for f in frames:
		var base := sheet.get_region(Rect2i(n * f, 0, n, n))
		for c in ["tl", "tr", "bl", "br"]:
			var im := base.duplicate()
			if c == "tr" or c == "br":
				im.flip_x()
			if c == "bl" or c == "br":
				im.flip_y()
			_cursor_frames["%d:%s" % [f, c]] = ImageTexture.create_from_image(im)

## The pre-flipped 8×8 Image actually drawn for this animation frame and corner.
func cursor_frame_image(frame: int, corner: String) -> Image:
	_ensure_cursor_frames()
	var tex: ImageTexture = _cursor_frames.get("%d:%s" % [frame, corner], null)
	return tex.get_image() if tex else null

## Offscreen composite of the four brackets at their dest origins (256×224, transparent).
## Headless-safe: built from the same pre-flipped frames _draw_cursor stamps. No viewport.
func cursor_composite_image(frame: int = -1) -> Image:
	_ensure_cursor_frames()
	var img := Image.create(IntegerScaler.BASE.x, IntegerScaler.BASE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var f := cursor_frame() if frame < 0 else frame
	var dests := cursor_dest_rects()
	for c in dests.keys():
		var tile := cursor_frame_image(f, String(c))
		if tile == null:
			continue
		if tile.get_format() != Image.FORMAT_RGBA8:
			tile.convert(Image.FORMAT_RGBA8)
		img.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), dests[c].position)
	return img

## Draw calls _draw_cursor issued, newest pass. Each entry: dest, src, flip_h, flip_v, tex_size, image.
func cursor_draw_log() -> Array:
	return _cursor_log

## The one seam _draw_cursor uses. The log records these exact dest/src/flip values, and the
## CanvasItem draw uses them too (no parallel "correct" description).
func _issue_cursor_blit(tex: Texture2D, dest: Rect2, src: Rect2, flip_h: bool = false, flip_v: bool = false) -> void:
	var im: Image = null
	if tex != null:
		im = tex.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			if im.get_format() != Image.FORMAT_RGBA8:
				im.convert(Image.FORMAT_RGBA8)
			im = im.duplicate()
	_cursor_log.append({
		"dest": dest, "src": src, "flip_h": flip_h, "flip_v": flip_v,
		"tex_size": tex.get_size() if tex else Vector2.ZERO, "image": im,
	})
	if tex == null:
		return
	# Never encode a flip as a negative source region (QC-027). Flags use a dest transform.
	if flip_h or flip_v:
		var ox := dest.position.x + (dest.size.x if flip_h else 0.0)
		var oy := dest.position.y + (dest.size.y if flip_v else 0.0)
		draw_set_transform(Vector2(ox, oy), 0.0, Vector2(-1.0 if flip_h else 1.0, -1.0 if flip_v else 1.0))
		draw_texture_rect_region(tex, Rect2(0, 0, dest.size.x, dest.size.y), src)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect_region(tex, dest, src)

func _draw_cursor() -> void:
	_cursor_log.clear()
	var tiles := cursor_tiles()
	if tiles.is_empty():
		return
	_ensure_cursor_frames()
	if _cursor_frames.is_empty():
		return
	var dests := cursor_dest_rects()
	var f := cursor_frame()
	var n := int(cursor_anim().get("frame_size", [8, 8])[0])
	for t in tiles:
		var tex: Texture2D = _cursor_frames.get("%d:%s" % [f, t.corner], null)
		if tex == null:
			continue
		# Positive dest, unflipped blit of a pre-flipped frame — stays inside the sheet.
		_issue_cursor_blit(tex, Rect2(dests[t.corner]), Rect2(0, 0, n, n), false, false)

func _on_image_tap(pos: Vector2i) -> void:
	_image_tap = pos

## The message box (2 lines max) currently shown, or [].
func current_box() -> PackedStringArray:
	if result_box >= 0 and result_box < result_boxes.size():
		return result_boxes[result_box]
	if _show > 0 and _qi < _queue.size():
		return BattleText.box_for(_queue[_qi], hero)
	return PackedStringArray()

func current_pop() -> String:
	if _show > 0 and _qi < _queue.size():
		return BattleText.pop_for(_queue[_qi])
	return ""

func _on_pointer(i: int) -> void:
	_select = i

func setup(m: BattleModel) -> void:
	model = m
	var gi := get_node_or_null("/root/GameInput") if is_inside_tree() else null
	if gi and not gi.pointer_select.is_connected(_on_pointer):
		gi.pointer_select.connect(_on_pointer)
	if gi and gi.has_signal("pointer_image") and not gi.pointer_image.is_connected(_on_image_tap):
		gi.pointer_image.connect(_on_image_tap)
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
	if _show > 0 and _qi < _queue.size():
		var e: Dictionary = _queue[_qi]
		if e.who == "EDRIC" and String(e.what) in ["hit", "miss"]:
			return "attack"
		if e.who != "EDRIC" and e.what == "hit":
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
	_sync_touch()
	queue_redraw()

## L3929: party targets list 4 party members in party order; row 5 is ALL for a
## group spell or item, else empty. M1 has only Edric; DRAUGHT is "1 ally".
func is_group_target() -> bool:
	return false

func party_target_labels() -> PackedStringArray:
	var out := PackedStringArray()
	var name := hero if hero != "" else (String(model.party.id) if model else "EDRIC")
	out.append(name)
	out.append("")
	out.append("")
	out.append("")
	out.append("ALL" if is_group_target() else "")
	return out

func labels() -> PackedStringArray:
	var out := PackedStringArray()
	if phase == PHASE_TARGET and target_kind == "party":
		return party_target_labels()
	if phase == PHASE_SPELL:
		for s in model.spell_entries():
			out.append(String(s.text))
		return out
	for c in model.commands():
		out.append(String(c.id))
	return out

func _sync_touch() -> void:
	if touch == null or not touch.has_method("set_items"):
		return
	# QC-043: once game-over is up, the wipe rows own the sidebar. The per-frame
	# edric tick must not redraw battle commands (CALL) over them.
	if result_menu_visible:
		touch.set_items(result_menu, result_cursor)
		return
	if _done or not result_boxes.is_empty() or not result_menu.is_empty():
		return
	var hl := cursor
	if phase == PHASE_SPELL:
		hl = spell_cursor
	elif phase == PHASE_TARGET:
		hl = target_index
	touch.set_items(labels(), hl)

func warden_state() -> String:
	if _show > 0 and _qi < _queue.size():
		var e: Dictionary = _queue[_qi]
		if e.who == "EDRIC" and e.what == "hit":
			return "hit"
		if e.who == "WARDEN" and String(e.what) in ["hit", "miss", "toll"]:
			return "attack"
	if model.enemy.glowing:
		return "tell"
	return "idle"

func _tick_anim() -> void:
	if _anim.is_empty():
		return
	var want := warden_state()
	if want != _anim_state:
		_anim_state = want; _anim_i = 0; _anim_t = 0
	var st: Dictionary = _anim.states[_anim_state]
	_anim_t += 1
	if _anim_t >= int(st.ticks[_anim_i]):
		_anim_t = 0
		if bool(st.get("loop", true)) or _anim_i < st.frames.size() - 1:
			_anim_i = (_anim_i + 1) % st.frames.size()

func enemy_frame() -> int:
	if _anim.is_empty():
		return 0
	return int(_anim.states[_anim_state].frames[_anim_i])

func _physics_process(_d: float) -> void:
	if model == null:
		return
	_tick_cursor()
	_tick_edric()
	if _done:
		queue_redraw()
		return
	_tick_anim()
	if _show > 0:
		_show -= 1
		if _show == 0 and _qi + 1 < _queue.size():
			_qi += 1
			_show = BattleModel.r("ACTION_SHOW_FRAMES")
		if _show == 0 and model.result != BattleModel.Result.NONE:
			_done = true
			finished.emit(model.result)
		elif _show == 0:
			_maybe_tutorial()
		queue_redraw()
		return
	_maybe_tutorial()
	var gi := get_node_or_null("/root/GameInput")
	_handle_input(gi)
	# Consume the dismiss frame after input is blocked, so a tap/CONFIRM that
	# closed a modal box cannot fall through and confirm a target (R4 / M1-07).
	if ignore_input_frames > 0:
		_image_tap = Vector2i(-1, -1)
		_select = -1
		ignore_input_frames -= 1
	queue_redraw()

static func command_line_y(i: int) -> int:
	if i < 0:
		return CMD_LINE_YS[0]
	if i >= CMD_LINE_YS.size():
		return CMD_LINE_YS[CMD_LINE_YS.size() - 1]
	return CMD_LINE_YS[i]


## Left-column rows in the 28×3 command box. PHASE_SPELL draws spell_entries()
## (STONE/BRACE + charges; 0-charge rows greyed). Otherwise the 5 commands.
func command_box_lines() -> Array:
	var out: Array = []
	if model == null or _done:
		return out
	if phase == PHASE_SPELL:
		var spells: Array = model.spell_entries()
		for i in spells.size():
			out.append({
				"text": String(spells[i].text),
				"enabled": bool(spells[i].enabled),
				"y": command_line_y(i),
				"cursor": i == spell_cursor and _show == 0,
			})
		return out
	var cmds := model.commands()
	for i in cmds.size():
		out.append({
			"text": BattleText.msg("CMD_LABEL_" + String(cmds[i].id)),
			"enabled": bool(cmds[i].enabled),
			"y": command_line_y(i),
			"cursor": i == cursor and _show == 0 and phase == PHASE_COMMAND,
		})
	return out


func _draw() -> void:
	if model == null:
		return
	if far_layer == null:
		var g := BattleModel.r("BACKDROP_GRAY_VALUE") / 255.0   # flat mid-value gray box (PLACEHOLDER)
		draw_rect(Rect2(0, 0, 256, 224), Color(g, g, g))
	var ep := Vector2(enemy_rect(model.formation, 1).position)
	for i in model.enemies.size():
		if int(model.enemies[i].hp) <= 0:
			continue
		var er := enemy_rect(model.formation, i + 1)
		var pos := Vector2(er.position)
		if i == 0:
			ep = pos
		if String(model.enemies[i].id) == "WARDEN" and _warden_tex and not _anim.is_empty():
			var fs := Vector2(_anim.frame_size[0], _anim.frame_size[1])
			draw_texture_rect_region(_warden_tex, Rect2(pos, fs), Rect2(Vector2(fs.x * enemy_frame(), 0), fs))
		else:
			draw_rect(Rect2(er), GREY)
	var pr := edric_rect()
	var pp := Vector2(pr.position)
	if _edric_tex and not _edric.is_empty():
		draw_texture_rect_region(_edric_tex, Rect2(pr), Rect2(Vector2(pr.size.x * edric_frame(), 0), Vector2(pr.size)))
	else:
		draw_rect(Rect2(pr), GREY)                 # gray-box fallback in the R3 frame
	# QC-008: rev b corner brackets, 1 px outside the tap frame.
	_draw_cursor()
	var pop := current_pop()
	if pop != "":
		var e: Dictionary = _queue[_qi]
		var on_enemy: bool = e.who == "EDRIC" and e.what != "heal"
		var pop_ep := ep
		if e.has("slot"):
			pop_ep = Vector2(enemy_rect(model.formation, int(e.slot) + 1).position)
		DevFont.draw(self, Vector2i(pop_ep + Vector2(POP_ENEMY)) if on_enemy else Vector2i(pp + Vector2(POP_PARTY)), pop)
	var box := current_box()
	if not box.is_empty():
		var br := message_box_rect()
		draw_rect(Rect2(br), BOX)
		draw_rect(Rect2(br.position + Vector2i(2, 2), br.size - Vector2i(4, 4)), Color.WHITE, false, 2.0)
		for li in box.size():
			DevFont.draw(self, Vector2i(br.position.x + 8, br.position.y + 8 + li * 8), box[li])
	draw_rect(BoxLayout.BOX, BOX)
	draw_rect(Rect2(BoxLayout.BOX.position + Vector2i(2, 2), BoxLayout.BOX.size - Vector2i(4, 4)), Color.WHITE, false, 2.0)
	if _done:
		if result_menu_visible:
			for i in result_menu.size():
				var y := BoxLayout.LINE_TOPS[i]
				var on := true if i >= result_menu_enabled.size() else bool(result_menu_enabled[i])
				DevFont.draw(self, Vector2i(24, y), result_menu[i], Color.WHITE if on else GREY)
				if i == result_cursor:
					DevFont.draw(self, Vector2i(16, y), ">", Color.WHITE if on else GREY)
		return
	for line in command_box_lines():
		var col := Color.WHITE if line.enabled else GREY
		DevFont.draw(self, Vector2i(CMD_TEXT_X, line.y), String(line.text), col)
		if line.cursor:
			DevFont.draw(self, Vector2i(16, line.y), ">")
	var who := hero if hero != "" else String(model.party.id)
	var hp := "%s %d/%d" % [who, int(model.party.hp), int(model.party.max_hp)]
	DevFont.draw(self, Vector2i(HP_COL_X, BoxLayout.LINE_TOPS[0]), hp)
	DevFont.draw(self, Vector2i(HP_COL_X, BoxLayout.LINE_TOPS[1]), MenuFormat.item_row("DRAUGHT", model.draughts))

func _living_target_indices() -> Array:
	var out: Array = []
	if model == null:
		return out
	for i in model.enemies.size():
		if int(model.enemies[i].hp) > 0:
			out.append(i)
	return out

func _step_target(delta: int) -> void:
	var live := _living_target_indices()
	if live.is_empty():
		return
	var i := live.find(target_index)
	if i < 0:
		target_index = int(live[0])
		return
	target_index = int(live[(i + delta) % live.size()])


func _maybe_tutorial() -> void:
	# SL 10:38 PT (L4402): 02–08 fire only at Edric's command prompt, before command
	# input enables, and never mid-targeting or mid-SPELL list. KO_01 still follows
	# "after the first enemy KO", on the next command prompt.
	if model == null or model.result != BattleModel.Result.NONE:
		return
	if commands_locked or ignore_input_frames > 0:
		return
	if phase != PHASE_COMMAND:
		return
	var ids := BattleTutorials.pending(String(model.formation), tutorial_flags, model.round_no,
		int(model.party.hp), int(model.party.max_hp), model.tutorial_first_ko, int(model.draughts))
	if ids.is_empty():
		return
	if model.tutorial_first_ko and "ko" in ids:
		model.tutorial_first_ko = false
	need_tutorial.emit(",".join(ids))


## R4: while a modal SYSTEM box is up, battle input is blocked and queued taps are dropped.
func set_modal_lock(on: bool) -> void:
	commands_locked = on
	_image_tap = Vector2i(-1, -1)
	_select = -1
	if not on:
		ignore_input_frames = maxi(ignore_input_frames, 1)

func _handle_input(gi: Node) -> void:
	if commands_locked or ignore_input_frames > 0:
		_image_tap = Vector2i(-1, -1)
		_select = -1
		return
	if _image_tap.x >= 0:
		var idx := enemy_index_at(_image_tap)
		_image_tap = Vector2i(-1, -1)
		if apply_enemy_tap(idx) == &"confirm":
			_confirm_target()
			return
	if gi == null:
		return
	if gi.pressed(&"page_l") or gi.pressed(&"page_r") or gi.pressed(&"repeat"):
		_deny()
		_select = -1
		return
	var cmds := model.commands()
	if phase == PHASE_SPELL:
		_handle_spell_input(gi)
		return
	if phase == PHASE_TARGET:
		if gi.pressed(&"cancel"):
			_cancel_target()
			_sync_touch()
			return
		if target_kind == "enemy":
			if gi.pressed(&"down"):
				_step_target(1)
			elif gi.pressed(&"up"):
				_step_target(-1)
		else:
			if _handle_party_target_tap():
				return
			if gi.pressed(&"down"):
				_step_party_target(1)
			elif gi.pressed(&"up"):
				_step_party_target(-1)
		if gi.pressed(&"confirm"):
			_confirm_target()
		_select = -1
		return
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
	if pick >= 0:
		_confirm_command(pick)

func play_error_sfx() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("play_sfx"):
		ga.play_sfx("SFX_ERROR")

func _deny() -> void:
	play_error_sfx()

## Confirm a battle item-list row. Disabled (field-only) rows play sfx_error and do nothing.
func confirm_item_entry(entry: Dictionary) -> bool:
	if not bool(entry.get("enabled", false)):
		_deny()
		return false
	return true

func _party_target_slots() -> Array:
	var rows := party_target_labels()
	var out: Array = []
	for i in rows.size():
		if String(rows[i]) != "":
			out.append(i)
	return out

func _step_party_target(delta: int) -> void:
	var live := _party_target_slots()
	if live.is_empty():
		return
	var i := live.find(target_index)
	if i < 0:
		target_index = int(live[0])
		return
	target_index = int(live[(i + delta) % live.size()])

func _handle_party_target_tap() -> bool:
	if _select < 0:
		return false
	var rows := party_target_labels()
	var i := _select
	_select = -1
	if i < 0 or i >= rows.size() or String(rows[i]) == "":
		return false
	if i == target_index:
		_confirm_target()
		return true
	target_index = i
	_sync_touch()
	return false

func _confirm_command(i: int) -> void:
	var cmds := model.commands()
	if i < 0 or i >= cmds.size():
		return
	if not cmds[i].enabled:
		_deny()
		return
	var id := String(cmds[i].id)
	if id == "SPELL":
		phase = PHASE_SPELL
		spell_cursor = MenuFormat.first_live_row(model.spell_entries())
		pending_cmd = ""
		_sync_touch()
	elif id == "FIGHT":
		phase = PHASE_TARGET
		pending_cmd = id
		target_kind = "enemy"
		target_index = model.first_living_index()
		_sync_touch()
	elif id == "ITEM":
		phase = PHASE_TARGET
		pending_cmd = id
		target_kind = "party"
		target_index = 0
		_sync_touch()
	else:
		_play_command(id)

func _confirm_target() -> void:
	if pending_cmd == "":
		return
	_play_command(pending_cmd)

func _cancel_target() -> void:
	# CANCEL from STONE's enemy-target step returns to the SPELL list, not the command column.
	if pending_cmd == "STONE":
		phase = PHASE_SPELL
		target_kind = ""
		target_index = 0
		return
	phase = PHASE_COMMAND
	pending_cmd = ""
	target_kind = ""
	target_index = 0

func cancel_spell() -> void:
	phase = PHASE_COMMAND
	pending_cmd = ""
	_sync_touch()

func confirm_spell(i: int) -> void:
	var spells: Array = model.spell_entries()
	if i < 0 or i >= spells.size():
		return
	var sp: Dictionary = spells[i]
	if not bool(sp.enabled):
		_deny()
		return
	var sid := String(sp.id)
	pending_cmd = sid
	if String(sp.target) == "self":
		_play_command(sid)
		return
	phase = PHASE_TARGET
	target_kind = "enemy"
	target_index = model.first_living_index()
	_sync_touch()

func _handle_spell_input(gi: Node) -> void:
	var spells: Array = model.spell_entries()
	if spells.is_empty():
		cancel_spell()
		return
	if gi.pressed(&"cancel"):
		cancel_spell()
		return
	var pick := -1
	if _select >= 0:
		if _select == spell_cursor:
			pick = spell_cursor
		spell_cursor = clampi(_select, 0, spells.size() - 1)
		_select = -1
		_sync_touch()
	if gi.pressed(&"down"):
		spell_cursor = (spell_cursor + 1) % spells.size()
		_sync_touch()
	elif gi.pressed(&"up"):
		spell_cursor = (spell_cursor + spells.size() - 1) % spells.size()
		_sync_touch()
	elif gi.pressed(&"confirm"):
		pick = spell_cursor
	if pick >= 0:
		confirm_spell(pick)

func _play_command(id: String) -> void:
	var t := target_index
	if id == "FIGHT" and model.enemies.size() > 0:
		if t < 0 or t >= model.enemies.size() or int(model.enemies[t].hp) <= 0:
			t = model.first_living_index()
	model.play_round(id, t)
	_queue = model.log.duplicate()
	_qi = 0
	_show = BattleModel.r("ACTION_SHOW_FRAMES") if not _queue.is_empty() else 1
	phase = PHASE_COMMAND
	pending_cmd = ""
	target_kind = ""
	target_index = 0
	cursor = MenuFormat.first_live_row(model.commands())
	_sync_touch()
