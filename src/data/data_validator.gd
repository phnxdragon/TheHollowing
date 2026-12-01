## Validates data/ tables against Schemas. Used at boot (later) and in CI.
class_name DataValidator
extends RefCounted

## Returns error strings for one loaded table (empty = valid).
static func validate_table(t: CsvTable, schema: Dictionary) -> PackedStringArray:
	var errs: PackedStringArray = t.errors.duplicate()
	for col in schema["required"]:
		if not col in t.header:
			errs.append("%s: missing column '%s'" % [t.path, col])
	if not errs.is_empty():
		return errs
	var bible_re := RegEx.create_from_string(Schemas.BIBLE_SOURCE_RE)
	var ph_re := RegEx.create_from_string(Schemas.PLACEHOLDER_SOURCE_RE)
	var seen := {}
	var key: String = schema["key"]
	for r in t.rows:
		var where := "%s:%d" % [t.path, r["_line"]]
		var k: String = r[key]
		if k.strip_edges() == "":
			errs.append("%s: empty key" % where)
		elif seen.has(k):
			errs.append("%s: duplicate key '%s'" % [where, k])
		seen[k] = true
		var st: String = r["status"]
		var src: String = r["source"]
		if not st in Schemas.STATUS_VALUES:
			errs.append("%s: status '%s' not in %s" % [where, st, Schemas.STATUS_VALUES])
		elif st == "BIBLE" and bible_re.search(src) == null:
			errs.append("%s: BIBLE row needs a bible line ref in source, got '%s'" % [where, src])
		elif st == "PLACEHOLDER" and ph_re.search(src) == null:
			errs.append("%s: PLACEHOLDER source must be 'none', 'Pass12-PROPOSED Lnnn', or 'bible <8-hex> Lnnn', got '%s'" % [where, src])
		# QC-054: SYS_DATA_ERROR_01 is PLACEHOLDER text but its source must be the
		# bible-cite form (bible 8dd1a6aa L4495). Pass12-PROPOSED is not valid here.
		if k == "SYS_DATA_ERROR_01":
			var cite_re := RegEx.create_from_string(Schemas.BIBLE_CITE_SOURCE_RE)
			if cite_re.search(src) == null:
				errs.append("%s: SYS_DATA_ERROR_01 source must be 'bible <md5> Lnnn', got '%s'" % [where, src])
		for col in t.header:
			if col != "source" and not col in schema.get("may_be_blank", []) and String(r[col]).strip_edges() == "" and col in schema["required"]:
				errs.append("%s: required '%s' is blank (no silent defaults)" % [where, col])
	return errs

## Placeholder rows: status=PLACEHOLDER, or a key starting PLACEHOLDER_ (counted once).
static func count_placeholders(t: CsvTable, schema: Dictionary) -> int:
	var n := 0
	var key: String = schema["key"]
	for r in t.rows:
		if r.get("status", "") == "PLACEHOLDER" or String(r.get(key, "")).begins_with("PLACEHOLDER_"):
			n += 1
	return n
