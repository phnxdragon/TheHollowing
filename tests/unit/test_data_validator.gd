extends TestCase

func _table(header: PackedStringArray, rows: Array) -> CsvTable:
	var t := CsvTable.new()
	t.path = "mem"
	t.header = header
	var i := 2
	for r in rows:
		var d := {"_line": i}
		for c in header.size():
			d[header[c]] = r[c]
		t.rows.append(d)
		i += 1
	return t

const S := {"key": "id", "required": ["id", "status", "source"]}

func test_placeholder_none_ok() -> void:
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "none"]]), S).size(), 0)

func test_pass12_ok() -> void:
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "Pass12-PROPOSED L3600"]]), S).size(), 0)

func test_bible_needs_line() -> void:
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "none"]]), S).size(), 1)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "L2848"]]), S).size(), 0)

func test_bad_status_and_dupe() -> void:
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "FINAL", "none"], ["a", "PLACEHOLDER", "none"]]), S).size(), 2)

func test_missing_column() -> void:
	eq(DataValidator.validate_table(_table(["id", "status"], []), S).size(), 1)

func test_count() -> void:
	eq(DataValidator.count_placeholders(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "none"], ["b", "BIBLE", "L1"]]), S), 1)

func test_placeholder_bible_cite_ok() -> void:
	# Anchored bible cite: 8 or 32 hex digits, then L and digits (bible 12f9ee20 L4497).
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "bible 8dd1a6aa L4495"]]), S).size(), 0)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "bible 8dd1a6aa4d4986fe74bfba5356a91b40 L4495"]]), S).size(), 0)

func test_placeholder_rejects_free_text() -> void:
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "bible 8dd1a6aa L4495 (QC pass 26)"]]), S).size(), 1)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "SL ruling"]]), S).size(), 1)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "Pass7 loc 8"]]), S).size(), 1)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "L4495"]]), S).size(), 1)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "bible 8dd1a6a L4495"]]), S).size(), 1, "7 hex digits")
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "PLACEHOLDER", "bible 8dd1a6aa4d4986fe74bfba5356a91b4 L4495"]]), S).size(), 1, "31 hex digits")

func test_bible_rows_unchanged() -> void:
	# BIBLE rows still accept a bare Lnnn or a looser cite that contains one.
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "L2848"]]), S).size(), 0)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "Pass8 L2848"]]), S).size(), 0)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "bible 5abca4c2 SG-23 L3880"]]), S).size(), 0)
	eq(DataValidator.validate_table(_table(["id", "status", "source"], [["a", "BIBLE", "none"]]), S).size(), 1)
