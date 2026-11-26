## Thumb-side command column state (Pass 11 §6, CC-01). Pure, no node deps.
## Rows mirror the current command/list (5 per page on phones). Tapping a row that is
## not highlighted moves the highlight there (same as moving the cursor); tapping the
## highlighted row fires CONFIRM (Confirm is a second tap, no button of its own).
## Footer: PAGE_L, PAGE_R, BACK(=CANCEL). Output is abstract only:
##   {"select": absolute_index} or {"action": &"confirm"|&"cancel"|&"page_l"|&"page_r"}.
class_name ThumbColumn
extends RefCounted

const FOOTER: Array[StringName] = [&"page_l", &"page_r", &"cancel"]

var rows_per_page := ThumbBarLayout.PHONE_ROWS
var item_count := 0
var highlighted := 0
var page := 0

func set_items(count: int, highlight: int = 0) -> void:
	item_count = count
	set_highlight(highlight)

## The UI reports its own cursor moves (keyboard/pad) so both surfaces stay in sync.
func set_highlight(i: int) -> void:
	highlighted = clampi(i, 0, maxi(0, item_count - 1))
	page = highlighted / rows_per_page

func page_count() -> int:
	return maxi(1, (item_count + rows_per_page - 1) / rows_per_page)

func visible_rows() -> int:
	return clampi(item_count - page * rows_per_page, 0, rows_per_page)

func tap_row(row: int) -> Dictionary:
	if row < 0 or row >= visible_rows():
		return {}
	var idx := page * rows_per_page + row
	if idx == highlighted:
		return {"action": &"confirm"}
	highlighted = idx
	return {"select": idx}

func can_page_l() -> bool:
	return page > 0

func can_page_r() -> bool:
	return page < page_count() - 1

func tap_footer(i: int) -> Dictionary:
	if i < 0 or i >= FOOTER.size():
		return {}
	var a := FOOTER[i]
	if a == &"page_l" and not can_page_l():
		return {"deny": true, "action": a}
	if a == &"page_r" and not can_page_r():
		return {"deny": true, "action": a}
	return {"action": a}
