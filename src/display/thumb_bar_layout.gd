## Phone thumb-side command column (Pass 11 §6, CC-01 LOCKED 2026-11-25):
## 5 battle rows >= 56 pt, 8 pt gaps, then 8 pt gap + one footer row >= 44 pt holding
## PAGE_L, PAGE_R and Back. Total 5*56 + 4*8 + 8 + 44 = 364 pt. Confirm = second tap
## on the highlighted row (no button). pt -> px via the device screen scale.
## Tablets/PC may use more rows if they fit (max_rows > 5).
## Touchscreen PC: the column width is capped at PC_COL_MAX_PT (240 DIP, APPROVED, Pass 11 §6
## decisions log 2026-11-26) so it doesn't become a 440 px slab; it stays 8 pt from the image.
## Pure math, no node deps.
class_name ThumbBarLayout
extends RefCounted

const ROW_PT := 56
const GAP_PT := 8
const FOOTER_PT := 44
const PHONE_ROWS := 5
const MARGIN_PT := 8          # >= 8 pt gap on the image side (in-image rows are secondary targets).
                              # The outer edge is the safe-area edge already, so no margin there.
const FOOTER_BUTTONS := 3     # PAGE_L, PAGE_R, BACK
const MIN_TARGET_PT := 44
const TOUCH := "res://data/ui/touch_rules.csv"

static func row_pt() -> int:
	return DataTables.int_of(TOUCH, "TOUCH_ROW_PT")

static func gap_pt() -> int:
	return DataTables.int_of(TOUCH, "TOUCH_GAP_PT")

static func margin_pt() -> int:
	return DataTables.int_of(TOUCH, "TOUCH_MARGIN_PT")

static func column_height_pt(rows: int) -> int:
	return rows * row_pt() + (rows - 1) * gap_pt() + gap_pt() + FOOTER_PT

## bar: the side-bar rect in px (from IntegerScaler). pt_px: px per pt (iOS @3x = 3).
## rows: PHONE_ROWS on phones; on tablets/PC pass max_rows to use more if they fit.
## image_on_left: true for the right bar (image is to its left).
## max_w_pt: column width cap in pt/DIP (0 = none; phones use the full bar).
static func pc_col_max_pt() -> int:
	return DataTables.int_of("res://data/ui/touch_rules.csv", "PC_COL_MAX_PT", "value")

static func compute(bar: Rect2i, pt_px: float, rows: int = PHONE_ROWS, max_rows: int = PHONE_ROWS, image_on_left: bool = true, max_w_pt: int = 0) -> Result:
	var r := Result.new()
	var n := rows
	while n < max_rows and column_height_pt(n + 1) * pt_px <= bar.size.y:
		n += 1
	r.rows = n
	r.height_pt = column_height_pt(n)
	var h := int(ceil(r.height_pt * pt_px))
	var margin := int(ceil(margin_pt() * pt_px))
	var w := bar.size.x - margin
	if max_w_pt > 0:
		w = mini(w, int(floor(max_w_pt * pt_px)))
	var footer_w := (w - (FOOTER_BUTTONS - 1) * int(ceil(GAP_PT * pt_px))) / FOOTER_BUTTONS
	r.fits = h <= bar.size.y and w >= int(ceil(row_pt() * pt_px)) and footer_w >= int(ceil(MIN_TARGET_PT * pt_px))
	var y := bar.position.y + (bar.size.y - h) / 2
	var x := bar.position.x + margin if image_on_left else bar.end.x - margin - w
	var row_h := int(round(row_pt() * pt_px))
	var gap := int(round(gap_pt() * pt_px))
	for i in n:
		r.rows_px.append(Rect2i(x, y, w, row_h))
		y += row_h + gap
	var fh := int(round(FOOTER_PT * pt_px))
	var fx := x
	for i in FOOTER_BUTTONS:
		r.footer_px.append(Rect2i(fx, y, footer_w, fh))
		fx += footer_w + gap
	return r

class Result:
	extends RefCounted
	var rows := 0
	var height_pt := 0
	var fits := false
	var rows_px: Array[Rect2i] = []
	var footer_px: Array[Rect2i] = []   # [PAGE_L, PAGE_R, BACK]
