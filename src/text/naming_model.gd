## M1-07 naming screen core (pure). Pass 7 §7 + Pass 11 §4/§6 + SL 12:30 PT L4421
## (bible 1d5acecf) and SL 12:37 PT L4422 (bible 455fb3cc).
##  - Page 1: A–Z (26). Page 2: a–z plus - ' . (29). No digits, no space. Case kept.
##  - Cap: HERO_NAME_MAX (5). A 6th letter is a silent no-op (no sfx_error).
##  - Default EDRIC, cursor starts on END. END on an empty name restores the default
##    and confirms. END is never greyed.
##  - BACK on an empty name is silent. Page switch keeps row/col and clamps.
##  - Pad: rows wrap; right off column 6 goes to END. Labels ABC/abc/BACK/END are ruled.
##  - Grid holds letters only. PAGE/BACK/END are side-column targets.
class_name NamingModel
extends RefCounted

const COLS := 6
const ROWS := 5
const PAGES := "res://data/text/naming_pages.csv"
const CMD_END := "END"
const CMD_BACK := "BACK"
const LABEL_ABC := "ABC"  # ruled, bible 455fb3cc L4422
const LABEL_ABC_LOWER := "abc"

var name := ""
var page := 1
var cursor := 0
var on_end := true
var done := false
var cells: PackedStringArray = []
var _end_row := 0

func _init() -> void:
	name = default_name()
	page = 1
	_reload_cells()
	jump_to_end()

static func default_name() -> String:
	return String(DataTables.row("res://data/text/text_defaults.csv", "HERO_DEFAULT_NAME")["value"])

static func max_len() -> int:
	return DataTables.int_of("res://data/text/text_rules.csv", "HERO_NAME_MAX", "value")

static func glyphs_for(page_no: int) -> String:
	var t: Dictionary = DataTables.table(PAGES)
	var found := ""
	for id in t.keys():
		var r: Dictionary = t[id]
		if int(r["page"]) == page_no:
			found = String(r["glyphs"])
			break
	return found

func _reload_cells() -> void:
	cells = PackedStringArray()
	for c in glyphs_for(page):
		cells.append(c)

func page_len() -> int:
	return cells.size()

func set_page(p: int) -> void:
	if p != 1 and p != 2:
		return
	if page == p:
		return
	var stay := on_end
	var row := cursor / COLS
	var col := cursor % COLS
	page = p
	_reload_cells()
	if stay:
		return
	var idx := row * COLS + col
	if idx >= cells.size():
		idx = cells.size() - 1
	cursor = idx

func jump_to_end() -> void:
	if not on_end:
		_end_row = cursor / COLS
	on_end = true

func cancel() -> void:
	if name.length() > 0:
		name = name.substr(0, name.length() - 1)

func confirm() -> void:
	if on_end:
		_fire_end()
	elif cursor >= 0 and cursor < cells.size():
		_type(cells[cursor])

## Q1 tap: letter index, or CMD_END. First tap highlights, second (already on it) fires.
func tap(target) -> void:
	if done:
		return
	if typeof(target) == TYPE_STRING and String(target) == CMD_END:
		if on_end:
			_fire_end()
		else:
			jump_to_end()
		return
	var i := int(target)
	if i < 0 or i >= cells.size():
		return
	if on_end or i != cursor:
		on_end = false
		cursor = i
	else:
		_type(cells[i])

func move(dx: int, dy: int) -> void:
	if on_end:
		if dx < 0:
			_return_from_end(COLS - 1)
		elif dx > 0:
			_return_from_end(0)
		return
	var row := cursor / COLS
	var col := cursor % COLS
	if dx != 0:
		if dx > 0:
			var c := col + 1
			while c < COLS:
				var idx := row * COLS + c
				if idx < cells.size():
					cursor = idx
					return
				c += 1
			_end_row = row
			on_end = true
			return
		var c := col - 1
		while c >= 0:
			var idx := row * COLS + c
			if idx < cells.size():
				cursor = idx
				return
			c -= 1
		for c2 in range(COLS - 1, -1, -1):
			var idx := row * COLS + c2
			if idx < cells.size():
				cursor = idx
				return
		return
	if dy != 0:
		var r := row
		for _i in ROWS:
			r = posmod(r + dy, ROWS)
			var idx := r * COLS + col
			if idx < cells.size():
				cursor = idx
				return

func _return_from_end(col: int) -> void:
	var row := clampi(_end_row, 0, ROWS - 1)
	var idx := row * COLS + col
	if idx >= cells.size():
		idx = cells.size() - 1
	cursor = idx
	on_end = false

func _type(ch: String) -> void:
	if name.length() < max_len():
		name += ch

func _fire_end() -> void:
	if done:
		return
	if name.is_empty():
		name = default_name()
	if name.length() > 0 and name.length() <= max_len() and TextFit.check_name(name).is_empty():
		done = true

func valid() -> bool:
	return name.length() > 0 and name.length() <= max_len() and TextFit.check_name(name).is_empty()
