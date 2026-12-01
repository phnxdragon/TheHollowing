## M1-09 text engine core (pure, headless-testable). Plays a run of box rows from
## data/text/strings_en.csv in order. Ticks once per fixed 60 Hz logic step.
##
## Rules (Pass 7 §1/§4, Pass 11 §4/§6):
##  - Text crawls at FRAMES_PER_CHAR (2 default; Slow/Fast PLACEHOLDER). Oru (speed=slow) always Slow.
##  - CANCEL held speeds up the crawl. It never skips a hold box.
##  - CONFIRM (or a tap, which GameInput injects as CONFIRM) on a fully shown box advances it.
##    CONFIRM while text is still crawling shows the rest of the box (assumption, see gaps).
##  - hold boxes: no text, play HOLD_BOX_FRAMES (PLACEHOLDER, bible says 2-4 s), then advance on
##    their own. Input can't skip them.
##  - auto boxes (whispers): 1 line, dismiss after WHISPER_FRAMES (90) with no input.
##  - choice boxes: YES / NO on the last line; left/right moves, CONFIRM picks. Result in `choices`.
##  - tutorial pairs (input = touch | press): only the row matching the last-used input kind
##    shows. The kind is snapshotted when the pair is reached (when that box opens). A
##    device switch while the box is open does not change it or reveal the other variant
##    (SG-11 / L4420, QC-019).
##  - {HERO} -> hero name, {CONFIRM} -> the platform confirm glyph (<= 3 chars).
##  - Modal (Pass 11 §6 R4): while the model is active it consumes every input.
class_name TextBoxModel
extends RefCounted

signal box_shown(key: String)

enum Phase { IDLE, CRAWL, WAIT, HOLD, AUTO, CHOICE, DONE }

const RULES := "res://data/text/text_rules.csv"

var rows: Array = []              # raw rows (Dictionary) in play order
var hero := "EDRIC"
var confirm_glyph := "A"
var input_kind: Callable          # () -> StringName (&"touch" | &"press")
var _locked_kind := &""           # snapshotted when a touch/press row is reached (QC-019)
var text_speed := &"default"      # player option: default | slow | fast
## M1-13 ruling 12:08 PT (6): CANCEL advances a waiting box like CONFIRM (stall boxes). It never
## touches HOLD or AUTO boxes, so holds are never skipped. Off by default.
var cancel_advances := false
## When the 90-frame whisper timer starts (A-04 pending in the bible): &"on_show" (current
## Pass 7 §4) or &"after_typed". Read from text_defaults.csv WHISPER_TIMER_START.
var whisper_timer_start: StringName = &"on_show"
var _whisper_timer := -1          # -1 = not started

var index := -1
var phase := Phase.IDLE
var shown := 0                    # characters revealed in the current box
var frames := 0                   # frames in the current phase
var choice_cursor := 0            # 0 = YES, 1 = NO
var choices := {}                 # key -> "YES" / "NO"
var shown_keys: Array = []             # keys actually shown, in order (headless playthrough proof)

var _crawl_acc := 0
var _full := ""

func _init(run_rows: Array = [], hero_name := "EDRIC", kind_fn := Callable(), glyph := "A") -> void:
	rows = run_rows
	hero = hero_name
	confirm_glyph = glyph
	input_kind = kind_fn if kind_fn.is_valid() else func() -> StringName: return &"press"
	whisper_timer_start = StringName(DataTables.row("res://data/text/text_defaults.csv", "WHISPER_TIMER_START")["value"])

static func rule(id: String) -> int:
	return DataTables.int_of(RULES, id, "value")

static func substitute(text: String, hero_name: String, glyph: String) -> String:
	return text.replace("{HERO}", hero_name).replace("{CONFIRM}", glyph.substr(0, rule("CONFIRM_GLYPH_MAX")))

func active() -> bool:
	return phase != Phase.IDLE and phase != Phase.DONE

func start() -> void:
	index = -1
	_locked_kind = &""
	_next()

func current() -> Dictionary:
	return rows[index] if index >= 0 and index < rows.size() else {}

## Full substituted text of the current box ("\n" separates the up-to-3 lines).
func full_text() -> String:
	return _full

## What is drawn this frame.
func visible_text() -> String:
	return _full.substr(0, shown)

func lines() -> PackedStringArray:
	return visible_text().split("\n")

func prompt_visible() -> bool:
	return phase == Phase.WAIT or phase == Phase.CHOICE

func frames_per_char() -> int:
	var r := current()
	if String(r.get("speed", "default")) == "slow" or text_speed == &"slow":
		return rule("FRAMES_PER_CHAR_SLOW")
	if text_speed == &"fast":
		return rule("FRAMES_PER_CHAR_FAST")
	return rule("FRAMES_PER_CHAR_DEFAULT")

## One logic step. `act` holds this step's abstract actions:
## {confirm: bool (pressed this step), cancel_held: bool, left: bool, right: bool}.
## Returns true while the model is still modal (caller must not pass input on).
func tick(act: Dictionary = {}) -> bool:
	if not active():
		return false
	frames += 1
	match phase:
		Phase.CRAWL:
			var step := 1 * (rule("CANCEL_HELD_SPEEDUP") if act.get("cancel_held", false) else 1)
			_crawl_acc += step
			var fpc := frames_per_char()
			while _crawl_acc >= fpc and shown < _full.length():
				_crawl_acc -= fpc
				shown += 1
				# newlines are layout, not crawl time
				while shown < _full.length() and _full[shown - 1] == "\n":
					shown += 1
			if act.get("confirm", false):
				shown = _full.length()
			if shown >= _full.length():
				phase = Phase.CHOICE if _mode() == "choice" else Phase.WAIT
				frames = 0
		Phase.WAIT:
			if act.get("confirm", false) or (cancel_advances and act.get("cancel", false)):
				_next()
		Phase.CHOICE:
			if act.get("left", false) or act.get("up", false):
				choice_cursor = 0
			elif act.get("right", false) or act.get("down", false):
				choice_cursor = 1
			elif act.has("select"):
				# tap on YES/NO: first tap highlights, second tap on the highlighted one picks (Q1 rule)
				if int(act["select"]) == choice_cursor:
					_pick()
				else:
					choice_cursor = int(act["select"])
			elif act.get("confirm", false):
				_pick()
			elif act.get("cancel", false):
				choice_cursor = 1
				_pick()
		Phase.HOLD:
			if frames >= rule("HOLD_BOX_FRAMES"):
				_next()
		Phase.AUTO:
			# whispers crawl like any text; no input touches them (Pass 7 §4)
			if shown < _full.length():
				_crawl_acc += 1
				var fpc := frames_per_char()
				while _crawl_acc >= fpc and shown < _full.length():
					_crawl_acc -= fpc
					shown += 1
			if _whisper_timer >= 0:
				_whisper_timer += 1
				if _whisper_timer >= rule("WHISPER_FRAMES"):
					_next()
			elif shown >= _full.length():
				_whisper_timer = 0      # after_typed: counting starts on the next frame
	return active()

func _pick() -> void:
	choices[String(current().get("key", ""))] = "YES" if choice_cursor == 0 else "NO"
	_next()

func _mode() -> String:
	return String(current().get("mode", "normal"))

func _next() -> void:
	index += 1
	while index < rows.size():
		var r: Dictionary = rows[index]
		var want := String(r.get("input", "any"))
		if want != "any" and _locked_kind == &"":
			_locked_kind = StringName(input_kind.call()) if input_kind.is_valid() else &"press"
		var kind := _locked_kind if _locked_kind != &"" else StringName(input_kind.call())
		if want == "any" or want == String(kind):
			break
		index += 1
	if index >= rows.size():
		phase = Phase.DONE
		_full = ""
		shown = 0
		return
	var r: Dictionary = rows[index]
	var shown_key := String(r.get("key", ""))
	shown_keys.append(shown_key)
	box_shown.emit(shown_key)
	frames = 0
	_crawl_acc = 0
	_whisper_timer = -1
	choice_cursor = 0
	_full = substitute(String(r.get("text", "")).replace("\\n", "\n"), hero, confirm_glyph)
	shown = 0
	match String(r.get("mode", "normal")):
		"hold":
			phase = Phase.HOLD
		"auto":
			phase = Phase.AUTO
			if whisper_timer_start == &"on_show":
				_whisper_timer = 0
		_:
			phase = Phase.CRAWL

## Box chrome for the current row (what the view draws besides the text).
func chrome() -> Dictionary:
	var r := current()
	var tag := String(r.get("speaker", ""))
	return {
		"border": String(r.get("border", "white")),       # white | broken (Oru, whispers)
		"portrait": String(r.get("portrait", "0")) == "1",
		"portrait_id": TextBoxModel.portrait_for(tag),
		"tag": "" if tag == "SYSTEM" else substitute(tag, hero, confirm_glyph),
		"hold": phase == Phase.HOLD,
		"one_line": _mode() == "auto",
	}

static func portrait_for(tag: String) -> String:
	for r in CsvTable.load_file("res://data/text/portraits.csv").rows:
		if tag in String(r["speaker_tags"]).split("|"):
			return String(r["id"])
	return ""

## Rows of one or more scenes (strings_en.csv `scene` column), in file order.
static func scene_rows(scenes: Array) -> Array:
	var out: Array = []
	for r in CsvTable.load_file("res://data/text/strings_en.csv").rows:
		if String(r["scene"]) in scenes:
			out.append(r)
	return out
