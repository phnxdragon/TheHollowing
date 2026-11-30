## M1-13 shop logic (headless). Stock from data/items/shops.csv, prices from
## data/items/items.csv (never hardcoded). Rulings: SG-07 11:16 PT, M1-13 12:08 PT,
## sfx_buy 12:12 PT. Column rows: stock rows, empty rows (no hit area), row 5 LEAVE.
## One item per CONFIRM. A full stack (Pass 9 §2: 9) or a short purse is a spoken
## failure: the row stays enabled and nothing changes.
class_name ShopModel
extends RefCounted

enum Result { BOUGHT, NO_GELD, FULL, LEAVE, NONE }

const SHOPS := "res://data/items/shops.csv"
const ITEMS := "res://data/items/items.csv"
const ROWS := 5          # CC-01 column: 5 rows per page (ThumbBarLayout.PHONE_ROWS)
const LEAVE_ROW := 4     # row 5 (ruling 12:08 (1))
const LEAVE_LABEL := "LEAVE"

var shop_id := ""
var stock_rows: Array = []   # [{item, name, price}]
var cursor := 0
var geld := 0
var items: Array = []        # [[item_id, count]] (SaveState shape), shared with the caller

## Stock rows still on sale. A row whose lost_at flag is set is gone.
static func stock(id: String, flags: Dictionary = {}) -> Array:
	var out := []
	for r in CsvTable.load_file(SHOPS).rows:
		if String(r.shop) != id:
			continue
		var lost := String(r.get("lost_at", ""))
		if lost != "" and int(flags.get(lost, 0)) != 0:
			continue
		var it := DataTables.row(ITEMS, String(r.item))
		out.append({"item": String(r.item), "name": String(it.name), "price": int(it.price)})
	return out

func _init(id: String = "", purse: int = 0, bag: Array = [], flags: Dictionary = {}) -> void:
	shop_id = id
	geld = purse
	items = bag
	stock_rows = stock(id, flags)
	cursor = 0

## Five column labels: stock rows, "" for empty rows, LEAVE on row 5.
func labels() -> PackedStringArray:
	var out := PackedStringArray()
	for i in ROWS:
		if i < stock_rows.size() and i != LEAVE_ROW:
			out.append(MenuFormat.shop_row(String(stock_rows[i].name), int(stock_rows[i].price)))
		elif i == LEAVE_ROW:
			out.append(LEAVE_LABEL)
		else:
			out.append("")
	return out

func selectable(i: int) -> bool:
	return i == LEAVE_ROW or (i >= 0 and i < stock_rows.size() and i < LEAVE_ROW)

## Cursor moves skip the empty rows (no hit area, ruling 12:08 (1)).
func move(step: int) -> void:
	var order := []
	for i in ROWS:
		if selectable(i):
			order.append(i)
	var k := order.find(cursor)
	if k < 0:
		cursor = int(order[0])
		return
	cursor = int(order[(k + step + order.size()) % order.size()])

func count_of(item_id: String) -> int:
	for e in items:
		if String(e[0]) == item_id:
			return int(e[1])
	return 0

func _add(item_id: String) -> void:
	for e in items:
		if String(e[0]) == item_id:
			e[1] = int(e[1]) + 1
			return
	items.append([item_id, 1])

## CONFIRM on row i. Qty 1. Order: full stack, then purse (a full stack is the limit the
## player cannot fix with geld).
func confirm(i: int) -> int:
	if not selectable(i):
		return Result.NONE
	if i == LEAVE_ROW:
		return Result.LEAVE
	var row: Dictionary = stock_rows[i]
	if count_of(String(row.item)) >= MenuFormat.shop_stack_cap():
		return Result.FULL
	if geld < int(row.price):
		return Result.NO_GELD
	geld -= int(row.price)
	_add(String(row.item))
	return Result.BOUGHT

## Reply box per result (Pass 7 §7 exact strings).
static func reply_key(result: int) -> String:
	match result:
		Result.BOUGHT:
			return "CH1_STALL_02"
		Result.NO_GELD:
			return "CH1_STALL_03"
		Result.FULL:
			return "CH1_STALL_05"
		Result.LEAVE:
			return "CH1_STALL_04"
	return ""

## GELD counter text (ruling 12:08 (3)): "GELD" on line 1, amount on line 2 (right-aligned by
## the drawer). Capped at GELD_CAP (Pass 11 §5).
static func geld_lines(amount: int) -> PackedStringArray:
	var cap := DataTables.int_of("res://data/stats/rules.csv", "GELD_CAP")
	return PackedStringArray(["GELD", str(clampi(amount, 0, cap))])
