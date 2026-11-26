## Art import validation (Pass 11 §3, §9 risk 2). M0 STUB-LEVEL checks:
## PNG signature, IHDR colour type 3 (indexed), PLTE entry count <= 16 per sheet
## (one 16-colour palette: 15 + transparent). TODO: per-tile palette checks for
## multi-palette sheets, 15-bit colour, scene palette budget (8+8), sprite size
## table, 8x8/16x16 grid alignment, region master palette <= 48.
extends RefCounted

static func check(path: String) -> PackedStringArray:
	var errs: PackedStringArray = []
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 33 or b.slice(0, 8) != PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10]):
		return PackedStringArray(["%s: not a PNG" % path])
	var w := b.decode_u32(16)
	var ctype := b[25]
	var depth := b[24]
	if ctype != 3:
		errs.append("%s: colour type %d, must be 3 (indexed)" % [path, ctype])
	if depth > 8:
		errs.append("%s: bit depth %d" % [path, depth])
	var pos := 8
	while pos + 8 <= b.size():
		var len := (b[pos] << 24) | (b[pos + 1] << 16) | (b[pos + 2] << 8) | b[pos + 3]
		var typ := b.slice(pos + 4, pos + 8).get_string_from_ascii()
		if typ == "PLTE" and len / 3 > 16:
			errs.append("%s: palette has %d entries (max 16)" % [path, len / 3])
		if typ == "IEND":
			break
		pos += 12 + len
	return errs
