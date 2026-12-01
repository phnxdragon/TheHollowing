## M1-11 field logic (headless): grid walking with collision, facing, talk and trigger events.
## Fed abstract actions once per 60 Hz tick (never devices, Pass 11 §6). Speed is data
## (WALK_FRAMES_PER_METATILE, PLACEHOLDER until the SL sets walk speed).
class_name FieldModel
extends RefCounted

const RULES := "res://data/field/field_rules.csv"
const DIRS := {&"up": Vector2i(0, -1), &"down": Vector2i(0, 1), &"left": Vector2i(-1, 0), &"right": Vector2i(1, 0)}

var map: FieldMap
var cell := Vector2i.ZERO
var facing := &"down"
var moving := false
var move_from := Vector2i.ZERO
var move_frame := 0
var steps := 0
var walk_frames := 16
var flags := {}                 # event flags (shared with PlaySession when one is running)

func _init(m: FieldMap = null) -> void:
	walk_frames = DataTables.int_of(RULES, "WALK_FRAMES_PER_METATILE")
	if m != null:
		map = m
		cell = m.start_cell
		facing = m.start_facing

## Pixel offset of the walker inside the move (0..metatile px) for views.
func pixel_pos() -> Vector2:
	var mt := DataTables.int_of(RULES, "METATILE_PX")
	var p := Vector2(cell * mt)
	if moving:
		var t := float(move_frame) / float(walk_frames)
		p = Vector2(move_from * mt).lerp(p, t)
	return p

func facing_cell() -> Vector2i:
	return cell + DIRS[facing]

## act: {up,down,left,right: held bools, confirm: pressed bool}. Returns events:
## [{type:"step", cell}, {type:"talk", npc}, {type:"trigger", trigger}, {type:"bump"}].
func tick(act: Dictionary) -> Array:
	var ev := []
	if moving:
		move_frame += 1
		if move_frame >= walk_frames:
			moving = false
			steps += 1
			ev.append({"type": "step", "cell": cell})
			var t := map.trigger_at(cell, flags)
			if not t.is_empty():
				ev.append({"type": "trigger", "trigger": t})
				return ev
			var ex := map.exit_at(cell, flags)
			if not ex.is_empty():
				ev.append({"type": "exit", "exit": ex})
				return ev
		else:
			return ev
	if act.get("confirm", false):
		var n := map.npc_at(facing_cell(), flags)
		if not n.is_empty() and npc_talkable(n, flags):
			ev.append({"type": "talk", "npc": n})
			return ev
		if map.has_method("is_well") and map.is_well(facing_cell()):
			ev.append({"type": "well"})
			return ev
		if map.has_method("is_shrine_face") and map.is_shrine_face(facing_cell()):
			ev.append({"type": "shrine"})
			return ev
	for d in [&"up", &"down", &"left", &"right"]:
		if act.get(String(d), false):
			facing = d
			var to: Vector2i = cell + DIRS[d]
			if map.blocked(to, flags):
				ev.append({"type": "bump"})
			else:
				move_from = cell
				cell = to
				moving = true
				move_frame = 0
			break
	return ev

## Talk if the NPC has a beat, pinned string keys or an open shop, and any need_flag is set.
static func npc_talkable(n: Dictionary, flags: Dictionary = {}) -> bool:
	var silent := String(n.get("silent_flag", ""))
	if silent != "" and int(flags.get(silent, 0)) != 0:
		return false
	var need := String(n.get("need_flag", ""))
	if need != "" and int(flags.get(need, 0)) == 0:
		return false
	if String(n.get("beat", "")) != "":
		return true
	# M1-13: a shop keeper talks while the shop has stock. After its shops.csv lost_at
	# flag is set (Tamar stall: ch1_dusk) the tile has no text (Pass 7 §7, locked).
	if String(n.get("shop", "")) != "":
		return not ShopModel.stock(String(n.shop), flags).is_empty()
	var keys = n.get("keys", [])
	return keys is Array and not keys.is_empty()

