## M1-09 naming screen core (pure). Pass 7 §7 scene 1 + Pass 11 §4/§6.
##  - Cap: HERO_NAME_MAX (5, Pass 11 §4 `{HERO}` row; Pass 7 "5 letters").
##  - Glyphs: the locked FONT_CHARSET (93) minus space as a leading/trailing character.
##  - Default EDRIC (Pass 7 §7). An empty name can't be confirmed (assumption, see gaps).
##  - Grid cells plus 2 command cells (BACK, END). Every cell is a tap target: a tap on an
##    unhighlighted cell highlights it, a tap on the highlighted cell fires it (Pass 11 §6 rule).
##  - CONFIRM types the highlighted glyph (or fires the command), CANCEL deletes the last glyph,
##    MENU jumps the cursor to END (dev layout proposal; the UI/UX Lead owns the final layout).
class_name NamingModel
extends RefCounted

const COLS := 16
const CMD_BACK := "BACK"
const CMD_END := "END"

var name := ""
var cursor := 0
var done := false
var cells: PackedStringArray = []

func _init() -> void:
	name = String(DataTables.row("res://data/text/text_defaults.csv", "HERO_DEFAULT_NAME")["value"])
	for c in TextFit.FONT_CHARSET:
		cells.append(c)
	cells.append(CMD_BACK)
	cells.append(CMD_END)

static func max_len() -> int:
	return DataTables.int_of("res://data/text/text_rules.csv", "HERO_NAME_MAX", "value")

func rows() -> int:
	return int(ceil(float(cells.size()) / COLS))

func move(dx: int, dy: int) -> void:
	var r := cursor / COLS + dy
	var c := cursor % COLS + dx
	r = posmod(r, rows())
	c = posmod(c, COLS)
	cursor = mini(r * COLS + c, cells.size() - 1)

func confirm() -> void:
	_fire(cells[cursor])

func cancel() -> void:
	if name.length() > 0:
		name = name.substr(0, name.length() - 1)

func jump_to_end() -> void:
	cursor = cells.size() - 1

## Tap on cell i (grid or command): highlight, or fire if already highlighted.
func tap(i: int) -> void:
	if i < 0 or i >= cells.size():
		return
	if i == cursor:
		_fire(cells[i])
	else:
		cursor = i

func _fire(cell: String) -> void:
	if done:
		return
	match cell:
		CMD_BACK:
			cancel()
		CMD_END:
			var n := name.strip_edges()
			if n.length() > 0 and TextFit.check_name(n).is_empty():
				name = n
				done = true
		_:
			if name.length() < max_len() and not (cell == " " and name.is_empty()):
				name += cell

func valid() -> bool:
	var n := name.strip_edges()
	return n.length() > 0 and n.length() <= max_len() and TextFit.check_name(n).is_empty()
