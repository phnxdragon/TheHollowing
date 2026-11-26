# PROPOSAL: `data/ui/layout_<device>.json` schema (for CL agreement; no data/ file written)

Status: PROPOSAL from the UI/UX Lead (M1-07 batch 2), for the Code Lead to accept or amend. Bible: Pass 11 §2 (scale from the live safe area), Pass 11 §6 (column CC-01, M1-07 rulings, input separate from UI). Example generated from the iPhone 15/16 sheet: `docs/ui/spec/layout-schema.example.json`.

## Principle
- **Runtime geometry is computed, not loaded.** `IntegerScaler` + `ThumbBarLayout` derive every rect from the live safe area (Pass 11 §2, CC-01). The JSON describes *what* goes in which slot and its minimums. Its `rect_pt` values are the worked example for that device, used by tests and by the layout checker.
- Units are **pt** (iOS points; Android dp; PC DIP at 100%). Rects are `[x, y, w, h]` **relative to the top-left of the live safe area**, so they don't change with orientation (insets are symmetric) and survive a different top inset (R1).

## Top level
| key | type | notes |
|---|---|---|
| `schema` | `"hollowing.ui.layout"` | fixed |
| `version` | int | bump on breaking change |
| `device` | string | `iphone15`, `iphone16pro`, `iphone11`, `win1080`, `default` (fallback for unknown devices: compute only) |
| `status` | `PROPOSAL` \| `LOCKED` | LOCKED only after an SL/CL sign-off |
| `source` | path | sheet SVG the numbers came from |
| `reference` | object | `screen_px`, `px_per_pt`, `insets_pt {l,r,t,b}`, `safe_pt [w,h]`, `scale`. Test fixture only; never read for layout at runtime |
| `screens` | map screen → screen object | `battle`, `field`, `text`, `menu`, … |

## Screen object
| key | type | notes |
|---|---|---|
| `hand` | `right` \| `left` | the example's handedness; runtime mirrors via the setting |
| `states` | map state → `{targets: [...]}` | battle: `command`, `list`, `target_enemy`, `target_party`, `review` (A-03), `modal` |

## Target object
| key | type | notes |
|---|---|---|
| `id` | string | stable, matches the spec tables (`cmd_fight`, `foot_back`, `pty_all`, `img_party_0`…) |
| `action` | abstract action | `UP…PAUSE` (Pass 11 §6) or a row action: `CONFIRM_ROW` (tap = cursor to slot; tap highlighted = CONFIRM, Q1). plus `REPEAT`, `SPEED` (A-03, Pass 11 §6) |
| `slot` | int 0–4 | row slot for list rows. Slots are fixed so the column never reflows |
| `anchor` | `thumb_bar` \| `opposite_bar` \| `image` \| `safe` | `thumb_bar`: column bar (right default). `opposite_bar`: the other bar (REPEAT/SPEED, A-03; the R1 fallback footer). `image`: game-px rect, scaled ×k at runtime. `safe`: whole safe area (modal advance, R4) |
| `rect_pt` | `[x,y,w,h]` | safe-relative pt (worked example). For `image` anchors, use `rect_gpx` instead |
| `rect_gpx` | `[x,y,w,h]` | game px (256×224) for in-image secondary targets; padded rect, sprite inside |
| `min_pt` | int | 56 battle rows / REPEAT, 44 footer / SPEED / secondary |
| `state_default` | `enabled` \| `disabled` | optional; runtime state comes from battle logic |
| `bible` | string | optional citation, e.g. `"Pass 11 §6 A-03"` |

## Validation (CI)
- Every `rect_pt` ≥ `min_pt` in both dimensions, inside the reference safe area, not over the image, ≥ 8 pt from any other target in the same state (same rules as `docs/ui/tools/check_layout.py`).
- `rect_gpx` targets clear of the Pass 11 §4 box, portrait window and tag.
- R1: if `reference.insets_pt.t` makes 364 pt not fit, the footer targets must carry `anchor: opposite_bar`.
- The CL's `ThumbBarLayout.compute()` output for `reference` must equal the JSON's `rect_pt` within 1 px; this catches drift between the sheets and the build.

## Open for the CL
1. JSON vs Godot `.tres` resource. JSON is proposed because the checker and spec generator are Python and the files diff cleanly.
2. Whether `rect_pt` is stored at all, or only slots/anchors/minimums with the example in tests. Rec: store it; it's the contract the checker verifies.
3. PC column width cap (240 DIP, LOCKED by SL approval) needs a `max_w_pt` field on the bar (schema still PROPOSAL).
