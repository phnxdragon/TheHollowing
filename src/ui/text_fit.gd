## 28x3 text-box fit check (Pass 7 / Pass 11 §4). MINIMAL M0 version.
## Rules implemented: lines split on "\n" (literal backslash-n in CSV or a real
## newline); each line <= 28 chars; <= 3 lines per box; boxes split on "{BOX}";
## {HERO} counts as its max length 5; speaker tag <= 12.
## NOT YET (M0 task 4): <= 4 boxes per beat, auto-wrap/word-break policy, other
## tokens, glyph set vs the 8x8 font, hold markers, Oru box rules (L677-680),
## name-length table (items/spells/etc. 8, combo line 16).
class_name TextFit
extends RefCounted

const COLS := 28
const ROWS := 3
const SPEAKER_MAX := 12
const TOKENS := {"{HERO}": 5}

static func display_len(s: String) -> int:
	var n := s.length()
	for tok in TOKENS:
		var c := s.count(tok)
		n += c * (TOKENS[tok] - tok.length())
	return n

static func check(text: String, speaker: String = "") -> PackedStringArray:
	var errs: PackedStringArray = []
	if speaker.length() > SPEAKER_MAX:
		errs.append("speaker '%s' is %d chars (max %d)" % [speaker, speaker.length(), SPEAKER_MAX])
	var norm := text.replace("\\n", "\n")
	var boxes := norm.split("{BOX}")
	for b in boxes.size():
		var lines := boxes[b].split("\n")
		if lines.size() > ROWS:
			errs.append("box %d has %d lines (max %d)" % [b + 1, lines.size(), ROWS])
		for i in lines.size():
			var l := display_len(lines[i])
			if l > COLS:
				errs.append("box %d line %d is %d chars (max %d): '%s'" % [b + 1, i + 1, l, COLS, lines[i]])
	return errs
