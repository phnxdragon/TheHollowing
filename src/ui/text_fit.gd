## 28x3 text validator (Pass 7 §1, §4; Pass 11 §4). Pure, no node deps; used by CI
## (tools/check_text.gd) and by the text engine for runtime wrap.
## Rules:
##  - one row = one box; lines split on "\n" (literal backslash-n in CSV); <= 3 lines;
##    each line <= 28 display chars ({HERO} = 5, {CONFIRM} = 3, L1070)
##  - wrap: no empty line inside a box, no leading/trailing/double spaces, no tabs
##  - font charset: the locked 93-glyph 8x8 set (FONT_CHARSET, CC-04)
##  - holds: mode=hold has no text, no speaker, no portrait (never skippable: engine)
##  - <= 4 boxes per speaker turn inside a beat; a touch/press pair counts as one box
##    (only one of the pair shows, L1071); a choice box ends the turn; holds don't count
##  - Oru (broken border, not auto): no speaker name, no portrait, always Slow, and
##    before Ch 9 never says "I" (L677-680)
##  - whispers (auto, and every whispers_en row): 1 line, all lowercase, wrapped in
##    "...", broken border, no name, no portrait (L683)
##  - speaker tag <= 12 (L3763); portrait only for the locked portrait cast (L629),
##    tag fits the top border at x 72 / 16 (L3747)
##  - names: items/spells/companions/enemies <= 8, token list names <= 8 (CC-05),
##    combo battle line <= 16 (L3756-3763)
class_name TextFit
extends RefCounted

const COLS := 28
const ROWS := 3
const SPEAKER_MAX := 12
const NAME_MAX := 8
const COMBO_LINE_MAX := 16
const MAX_BOXES_PER_TURN := 4
const ORU_REVEAL_CHAPTER := 9
const TOKENS := {"{HERO}": 5, "{CONFIRM}": 3}
## LOCKED font set (CC-04, SL 2026-11-25, Pass 11): printable ASCII minus the token braces
## and backslash (92) plus the em dash U+2014 (used for interruptions in Ch 2+) = 93 glyphs.
const FONT_CHARSET := " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz|~\u2014"

static func display_len(s: String) -> int:
	var n := s.length()
	for tok in TOKENS:
		n += s.count(tok) * (TOKENS[tok] - tok.length())
	return n

static func lines_of(text: String) -> PackedStringArray:
	return text.replace("\\n", "\n").split("\n")

static func _strip_tokens(s: String) -> String:
	for tok in TOKENS:
		s = s.replace(tok, "")
	return s

## Single-box checks. row keys: speaker, portrait, border, mode, speed, text, scene.
static func check_box(row: Dictionary, portrait_tags: Dictionary = {}) -> PackedStringArray:
	var errs: PackedStringArray = []
	var text: String = row.get("text", "")
	var mode: String = row.get("mode", "normal")
	var spk: String = row.get("speaker", "")
	var portrait: bool = String(row.get("portrait", "0")) == "1"
	var border: String = row.get("border", "white")
	if mode == "hold":
		if text != "" or spk != "" or portrait:
			errs.append("hold box must have no text, speaker or portrait")
		return errs
	if text.strip_edges() == "":
		errs.append("empty box (use mode=hold for silent beats)")
		return errs
	var lines := lines_of(text)
	if lines.size() > ROWS:
		errs.append("%d lines (max %d)" % [lines.size(), ROWS])
	for i in lines.size():
		var l := lines[i]
		var n := display_len(l)
		if n > COLS:
			errs.append("line %d is %d chars (max %d): '%s'" % [i + 1, n, COLS, l])
		if l == "":
			errs.append("line %d is empty" % (i + 1))
		elif l != l.strip_edges() or "  " in l or "\t" in l:
			errs.append("line %d has stray whitespace: '%s'" % [i + 1, l])
		for c in _strip_tokens(l):
			if not c in FONT_CHARSET:
				errs.append("line %d char '%s' (U+%04X) not in the font" % [i + 1, c, c.unicode_at(0)])
	var tag_len := display_len(spk)
	if tag_len > SPEAKER_MAX:
		errs.append("speaker '%s' is %d chars (max %d)" % [spk, tag_len, SPEAKER_MAX])
	var tr := BoxLayout.tag_rect(tag_len, portrait)
	if tr.end.x > BoxLayout.BOX.end.x - BoxLayout.GLYPH:
		errs.append("speaker tag overruns the top border")
	if portrait and not portrait_tags.is_empty() and not portrait_tags.has(spk):
		errs.append("speaker '%s' has no portrait in the locked list (L629)" % spk)
	var whisper := mode == "auto"
	if whisper:
		errs.append_array(check_whisper(text))
	if whisper or border == "broken":
		if spk != "" or portrait:
			errs.append("Oru/whisper box: no speaker name and no portrait (L678)")
		if border != "broken":
			errs.append("whisper must use Oru's broken border (L683)")
	if border == "broken" and not whisper:
		if row.get("speed", "default") != "slow":
			errs.append("Oru box must be Slow (L679)")
		if _chapter(row) > 0 and _chapter(row) < ORU_REVEAL_CHAPTER and RegEx.create_from_string("\\bI('|\\b)").search(_strip_tokens(text.replace("\\n", " "))) != null:
			errs.append("Oru says 'I' before the Ch 9 reveal (L680)")
	return errs

## A list/target name (item, spell, token list name, battle target): <= NAME_MAX, font glyphs only.
static func check_name(name: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if name.is_empty():
		out.append("empty name")
	if name.length() > NAME_MAX:
		out.append("name '%s' is %d chars, over %d" % [name, name.length(), NAME_MAX])
	for c in name:
		if not FONT_CHARSET.contains(c):
			out.append("name '%s' has glyph U+%04X outside FONT_CHARSET" % [name, c.unicode_at(0)])
	return out

## Combo name on the battle line: <= COMBO_LINE_MAX (16, Pass 11 §4), font glyphs only.
static func check_combo_line(line: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if line.is_empty() or line.length() > COMBO_LINE_MAX:
		out.append("combo line '%s' is %d chars (1..%d)" % [line, line.length(), COMBO_LINE_MAX])
	for c in line:
		if not FONT_CHARSET.contains(c):
			out.append("combo line '%s' has glyph U+%04X outside FONT_CHARSET" % [line, c.unicode_at(0)])
	return out

## Speaker tag: <= SPEAKER_MAX (12, Pass 11 §4) after {HERO} budgeting.
static func check_speaker(tag: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var n := display_len(tag)
	if n > SPEAKER_MAX:
		out.append("speaker '%s' is %d chars (max %d)" % [tag, n, SPEAKER_MAX])
	return out

static func check_whisper(text: String) -> PackedStringArray:
	var errs: PackedStringArray = []
	var lines := lines_of(text)
	if lines.size() != 1:
		errs.append("whisper must be 1 line")
	if text != text.to_lower():
		errs.append("whisper must be all lowercase")
	if not (text.begins_with("...") and text.ends_with("...")):
		errs.append("whisper must be wrapped in '...'")
	if display_len(text) > COLS:
		errs.append("whisper over %d chars" % COLS)
	return errs

static func _chapter(row: Dictionary) -> int:
	var s: String = row.get("scene", "")
	if s.begins_with("ch"):
		var n := s.substr(2).get_slice("_", 0)
		if n.is_valid_int():
			return int(n)
	return 0

## <= 4 boxes per speaker turn. rows: in file order. Returns [[key, message]].
static func check_turns(rows: Array) -> Array:
	var out: Array = []
	var beat := ""
	var spk := "\u0001"
	var count := 0
	var prev_input := ""
	for r in rows:
		if r.get("beat", "") != beat:
			beat = r.get("beat", ""); spk = "\u0001"; count = 0; prev_input = ""
		var mode: String = r.get("mode", "normal")
		if mode == "hold" or mode == "label":
			continue
		var s: String = r.get("speaker", "")
		if s != spk:
			spk = s; count = 0; prev_input = ""
		var inp: String = r.get("input", "any")
		# second half of a touch/press pair: same slot, not a new box
		if (inp == "press" and prev_input == "touch") or (inp == "touch" and prev_input == "press"):
			prev_input = ""
		else:
			count += 1
			prev_input = inp
		if count > MAX_BOXES_PER_TURN:
			out.append([r.get("key", "?"), "speaker '%s' has %d boxes in one turn (max %d, L626)" % [s, count, MAX_BOXES_PER_TURN]])
		if mode == "choice":
			spk = "\u0001"; count = 0
	return out

## Greedy word wrap for runtime text (e.g. item names in SYSTEM boxes). Returns lines
## of <= cols display chars; a word longer than cols is hard-split.
static func wrap(text: String, cols: int = COLS) -> PackedStringArray:
	var out: PackedStringArray = []
	var cur := ""
	for w in text.split(" ", false):
		var cand := w if cur == "" else cur + " " + w
		if display_len(cand) <= cols:
			cur = cand
			continue
		if cur != "":
			out.append(cur)
		cur = w
		while display_len(cur) > cols:
			out.append(cur.substr(0, cols))
			cur = cur.substr(cols)
	if cur != "":
		out.append(cur)
	return out

## Legacy single-string check (kept for callers/tests): text may hold {BOX} breaks.
static func check(text: String, speaker: String = "") -> PackedStringArray:
	var errs: PackedStringArray = []
	var boxes := text.replace("\\n", "\n").split("{BOX}")
	for b in boxes.size():
		for e in check_box({"text": boxes[b], "speaker": speaker if b == 0 else ""}):
			errs.append("box %d %s" % [b + 1, e])
	return errs
