## Read access to data/ tables by key (validated by CI; loud on missing values).
## Pure static helpers; caches per path.
class_name DataTables
extends RefCounted

static var _cache := {}

static func table(path: String) -> Dictionary:
	if not _cache.has(path):
		var t := CsvTable.load_file(path)
		var key: String = Schemas.TABLES[path]["key"]
		var by := {}
		for r in t.rows:
			by[r[key]] = r
		_cache[path] = by
	return _cache[path]

static func row(path: String, id: String) -> Dictionary:
	var t := table(path)
	if not t.has(id):
		push_error("data: %s has no row '%s'" % [path, id])
		return {}
	return t[id]

## Integer cell; fails loudly if missing or not an integer.
static func int_of(path: String, id: String, col: String = "value") -> int:
	var v := String(row(path, id).get(col, ""))
	if not v.is_valid_int():
		push_error("data: %s[%s].%s is not an int: '%s'" % [path, id, col, v])
	return int(v)

## Token list label (CC-05, Pass 11): data-driven `list_name` (<= 8) plus an optional
## marker tile id (masters). The full name is for boxes only.
static func token_list_label(token_id: String) -> Dictionary:
	var r := row("res://data/magic/tokens.csv", token_id)
	return {"text": r.get("list_name", ""), "icon": "" if r.get("marker_icon", "none") == "none" else r["marker_icon"]}

static func clear_cache() -> void:
	_cache.clear()
