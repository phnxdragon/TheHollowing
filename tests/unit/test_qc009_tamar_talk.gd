extends TestCase
## QC-009: on Tamar by day, CONFIRM on Old Man, Townswoman (washerwoman) and
## Child plays their bible Fresh lines (Pass 7 §7; bible c200bdd3). The beats
## are already in tamar_dev.json (9904798); this closes the gap through PlaySession.

const EXPECTED := {
	"OLD_MAN": {"beat": "ch1_tamar_3", "key": "CH1_TAMAR_03",
		"text": "Four hundred years,\nthat well. Never once\nrun dry."},
	"TOWNSWOMAN": {"beat": "ch1_tamar_4", "key": "CH1_TAMAR_04",
		"text": "Fog on the dunes last\nnight. In Kesh. Fog."},
	"CHILD": {"beat": "ch1_tamar_6", "key": "CH1_TAMAR_06",
		"text": "A pilgrim gave me a bell.\nIt won't ring for me."},
}

func _session() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node2D.new()
	tree.root.add_child(world)
	var s := PlaySession.new()
	world.add_child(s)
	s.audio_on = false
	s.start(world, null, 7, "TAMAR_DEV")
	return [world, s]

func _free(world: Node, s: PlaySession) -> void:
	if s != null and is_instance_valid(s):
		s.free()
	if world != null and is_instance_valid(world):
		world.free()

func _face(s: PlaySession, npc: Dictionary) -> void:
	s.field_model.cell = npc.cell + Vector2i(-1, 0)
	s.field_model.facing = &"right"
	if s.field_model.map.npc_at(s.field_model.facing_cell()).is_empty():
		s.field_model.cell = npc.cell + Vector2i(1, 0)
		s.field_model.facing = &"left"

func _npc(s: PlaySession, id: String) -> Dictionary:
	for n in s.field_model.map.npcs:
		if String(n.id) == id:
			return n
	return {}

func test_old_man_townswoman_and_child_play_their_fresh_lines() -> void:
	for id in EXPECTED:
		var pair := _session()
		var world: Node = pair[0]
		var s: PlaySession = pair[1]
		var npc := _npc(s, id)
		check(not npc.is_empty(), id)
		eq(String(npc.beat), String(EXPECTED[id].beat), id)
		_face(s, npc)
		var ev := s.field_model.tick({"confirm": true})
		eq(ev.size(), 1, id)
		eq(String(ev[0].type), "talk", id)
		s._talk(ev[0].npc)
		eq(s.state, &"text", id)
		eq(String(s.text.model.current().get("key", "")), String(EXPECTED[id].key), id)
		eq(s.text.model.full_text(), String(EXPECTED[id].text), id)
		_free(world, s)

func test_stall_keeper_opens_the_shop_not_a_tamar_line() -> void:
	# M1-13: the keeper has no Tamar talk beat; CONFIRM opens the stall (CH1_STALL_01).
	var pair := _session()
	var world: Node = pair[0]
	var s: PlaySession = pair[1]
	var npc := _npc(s, "STALL_KEEPER")
	check(not npc.is_empty())
	eq(String(npc.get("beat", "")), "")
	_face(s, npc)
	var ev := s.field_model.tick({"confirm": true})
	eq(ev.size(), 1)
	s._talk(ev[0].npc)
	eq(s.state, &"text")
	eq(String(s.text.model.current().get("key", "")), "CH1_STALL_01")
	_free(world, s)
