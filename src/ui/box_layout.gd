## Dialogue layout on the 256x224 image (Pass 11 §4, LOCKED 2026-11-25, L3738-3752).
## x, y from the top-left, 8 px border tiles. Layout spec, not game values.
class_name BoxLayout
extends RefCounted

const BOX := Rect2i(8, 160, 240, 56)            # 30 x 7 tiles, bottom edge y=215
const TEXT := Rect2i(16, 168, 224, 40)          # 28 chars x 3 lines
const LINE_TOPS: Array[int] = [170, 182, 194]   # 8 px glyphs, 4 px leading
const PROMPT := Rect2i(232, 208, 8, 8)          # on the bottom border
const PORTRAIT_WIN := Rect2i(8, 96, 56, 64)     # sits on the box's top-left corner
const PORTRAIT_ART := Rect2i(16, 104, 40, 48)   # inside the window's 8 px border
const TAG_Y := 160                              # written in the box's top border
const TAG_X_PORTRAIT := 72
const TAG_X_PLAIN := 16
const TAG_MAX_W := 96                           # 12 chars x 8 px
const GLYPH := 8
## Top variant (FF6-style): box y 8-63, portrait window y 64-127 below it.
const BOX_TOP := Rect2i(8, 8, 240, 56)
const PORTRAIT_WIN_TOP := Rect2i(8, 64, 56, 64)
## Framing rule: speaking characters stay out of x < 64, y 96-159 when a portrait shows.
const PORTRAIT_KEEP_OUT := Rect2i(0, 96, 64, 64)

static func tag_x(has_portrait: bool) -> int:
	return TAG_X_PORTRAIT if has_portrait else TAG_X_PLAIN

static func tag_rect(tag_len: int, has_portrait: bool, top_variant: bool = false) -> Rect2i:
	return Rect2i(tag_x(has_portrait), BOX_TOP.position.y if top_variant else TAG_Y, tag_len * GLYPH, GLYPH)
