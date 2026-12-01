## One-off: writes tests/fixtures/golden_save_v<FORMAT_VERSION>.json. Run ONLY when
## bumping the save format (then add the migration step). Never regenerate an old one.
extends SceneTree

func _initialize() -> void:
	var d := SaveState.empty()
	d.hero_name = "EDRIC"
	d.party = [{"id": "EDRIC", "level": 3, "xp": 75, "hp": 69, "mp_charges": [2, 0, 0, 0, 0, 0],
		"gear": {"weapon": "IRONSWD", "armor": "LEATHER", "helm": "HOOD", "charm": "WELLSTN", "token": "TAMAR"}}]
	d.items = [["DRAUGHT", 2], ["BITTERS", 1]]
	d.gear_bag = ["GLASSSAB"]
	d.key_items = []
	d.tokens = [{"id": "TAMAR", "element": "FIRE", "tier": 2, "charge": 5, "cracked": 1, "gray": 0}]
	d.companions = []
	d.hunger = 3
	d.geld = 123
	d.regions_lost = 0
	d.mist_zones[7] = 1
	d.town_text = {"TAMAR": 2}
	d.ledger = {"TAMAR": 1}
	d.returns = {"OTTILIE": 0}
	d.hush_tiles = 0
	d.chapter = 1
	d.event_flags = {"CH1_WARDEN_DOWN": 1}
	d.chest_flags = {"CISTERN_WELLSTN": 1}
	d.position = [12, 9]
	d.facing = "right"
	d.map = "broken_shrine"
	d.vehicle = ""
	d.playtime_frames = 216000
	var h := SaveCodec.make_header("manual", d, 4, "00000000000000000000000000golden", 1795651200)
	var p := "res://tests/fixtures/golden_save_v%d.json" % SaveCodec.FORMAT_VERSION
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(SaveCodec.encode(h, d))
	print("wrote ", p)
	quit(0)
