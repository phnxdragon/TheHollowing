## CI: 28x3 validator over every text table + name caps in data tables (Pass 7 §1, §4;
## Pass 11 §4). See src/ui/text_fit.gd for the rules.
extends SceneTree

const NAME_TABLES := ["res://data/stats/enemies.csv", "res://data/items/items.csv",
	"res://data/items/gear.csv", "res://data/magic/spells.csv"]
## CC-05: token names on lists are the place name, capped at 8 like items.
const LIST_NAME_TABLES := {"res://data/magic/token_list_names.csv": "list_name", "res://data/text/target_names.csv": "name"}

func _initialize() -> void:
	var errs := 0
	var n := 0
	var portraits := {}
	for r in CsvTable.load_file("res://data/text/portraits.csv").rows:
		for t in String(r["speaker_tags"]).split("|"):
			portraits[t] = r["id"]
	for p in Schemas.TABLES:
		var s: Dictionary = Schemas.TABLES[p]
		if not s.get("text", false):
			continue
		var t := CsvTable.load_file(p)
		for r in t.rows:
			n += 1
			var row: Dictionary = r
			if s.get("whispers", false):
				for e in TextFit.check_whisper(r["text"]):
					errs += _err(p, r, e)
				continue
			for e in TextFit.check_box(row, portraits):
				errs += _err(p, r, e)
		if not s.get("whispers", false):
			for e in TextFit.check_turns(t.rows):
				printerr("TEXT ERROR %s [%s] %s" % [p, e[0], e[1]])
				errs += 1
	for p in NAME_TABLES:
		for r in CsvTable.load_file(p).rows:
			var nm: String = r.get("name", r.get("id", ""))
			if nm.length() > TextFit.NAME_MAX:
				printerr("TEXT ERROR %s:%d name '%s' over %d (L3761)" % [p, r["_line"], nm, TextFit.NAME_MAX])
				errs += 1
	for p in LIST_NAME_TABLES:
		for r in CsvTable.load_file(p).rows:
			n += 1
			for e in TextFit.check_name(String(r[LIST_NAME_TABLES[p]])):
				printerr("TEXT ERROR %s:%d %s (CC-04/CC-05)" % [p, r["_line"], e])
				errs += 1
	for r in CsvTable.load_file("res://data/magic/combos.csv").rows:
		n += 1
		for e in TextFit.check_combo_line(String(r["battle_line"])):
			printerr("TEXT ERROR combos.csv:%d %s (Pass 11 §4)" % [r["_line"], e])
			errs += 1
	for r in CsvTable.load_file("res://data/text/portraits.csv").rows:
		for t in String(r["speaker_tags"]).split("|"):
			for e in TextFit.check_speaker(t):
				printerr("TEXT ERROR portraits.csv:%d %s (Pass 11 §4)" % [r["_line"], e])
				errs += 1
	# L4368 / L4370: no portraits in battle; speech is speaker + <=16; SYSTEM 28x3 stays.
	for e in BattleText.battle_text_errors():
		printerr("TEXT ERROR %s" % e)
		errs += 1
	print("TEXT boxes=%d errors=%d (28x3, <=4/turn, charset, holds, Oru/whisper rules, name caps, no battle portraits)" % [n, errs])
	quit(1 if errs > 0 else 0)

func _err(p: String, r: Dictionary, e: String) -> int:
	printerr("TEXT ERROR %s:%d [%s] %s" % [p, r["_line"], r[Schemas.TABLES[p]["key"]], e])
	return 1
