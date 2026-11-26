## Loads a data/ CSV into header + rows (Array[Dictionary]). Fails loudly.
class_name CsvTable
extends RefCounted

var path: String
var header: PackedStringArray = []
var rows: Array[Dictionary] = []
var errors: PackedStringArray = []

static func load_file(p: String) -> CsvTable:
	var t := CsvTable.new()
	t.path = p
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		t.errors.append("%s: cannot open (%s)" % [p, error_string(FileAccess.get_open_error())])
		return t
	if f.eof_reached() or f.get_length() == 0:
		t.errors.append("%s: empty file (header required)" % p)
		return t
	t.header = f.get_csv_line()
	var line_no := 1
	while not f.eof_reached():
		var cells := f.get_csv_line()
		line_no += 1
		if cells.size() == 1 and cells[0].strip_edges() == "":
			continue
		if cells.size() != t.header.size():
			t.errors.append("%s:%d: %d cells, header has %d" % [p, line_no, cells.size(), t.header.size()])
			continue
		var row := {"_line": line_no}
		for i in t.header.size():
			row[t.header[i]] = cells[i]
		t.rows.append(row)
	return t
