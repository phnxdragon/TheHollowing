# Input parity: abstract actions × touch / gamepad / keyboard — LOCKED

Bible (md5 73452ce6, 4320 lines; cited by Pass and §): Pass 11 §6 (abstract actions; button table; rebindable; no mouse required; touch layouts; A-03; SL rulings on M1-07 batch 2 in the decisions log), Pass 11 §2 (input latency ≤ 1 frame).
Status: **LOCKED** = in the bible. **PROPOSAL** = UI/UX Lead, not yet ruled. Gap G5 (pad conventions/glyphs) is **closed** by the SL ruling.

The Pass 11 §6 button table's A/B/X/Y names are **actions**, not physical buttons (LOCKED). Physical mapping per platform is below.

| Action | Touch (phone) | Gamepad (physical) | Keyboard default (all rebindable) | Status |
|---|---|---|---|---|
| UP / DOWN / LEFT / RIGHT | Field: virtual D-pad, left bar. Menus/battle: tap a row moves the cursor (Q1) | D-pad, left stick | Arrow keys (see conflict K1 re WASD) | touch/pad LOCKED; arrows PROPOSAL |
| CONFIRM | Tap the highlighted row/target (CC-01, Q1). Field: A button, right bar. Text: tap anywhere; modal boxes consume the tap (R4) | Bottom face (Xbox A, PlayStation Cross, Deck A). Nintendo layout: right face (A). Options toggle swaps CONFIRM/CANCEL | **Enter** or **Z** | LOCKED |
| CANCEL | Footer BACK (CC-01). Field: B button. Text: hold anywhere = speed up, never skips hold boxes | Right face (Xbox B, PlayStation Circle, Deck B). Nintendo layout: bottom face (B). Hold = speed text, never skips holds | **Esc** or **X** (hold = speed text) | LOCKED |
| MENU | Field: MENU button, right bar | Top face (Xbox Y, PS Triangle, Nintendo X) | C | pad/key PROPOSAL (P1) |
| PAGE_L / PAGE_R | Footer PAGE_L / PAGE_R; greyed with no other page | L / R shoulder | **A** / **S** | LOCKED |
| PAUSE | App backgrounded = pause + suspend save (Pass 11 §2). On-screen control not yet placed (field HUD sheet) | Start / Options / + | **P**; **Esc** also pauses **only in the field when nothing is open** to cancel | LOCKED; touch gap |
| REPEAT (A-03) | REPEAT button, opposite bar, ≥ 56 pt; tap at command entry = REVIEW queue; REPEAT ✓ = run; greyed on round 1 / after a party change | Action "Y" at command entry; physical left face (Xbox X, PS Square, Nintendo Y) | **R** | LOCKED; physical button PROPOSAL (P1) |
| SPEED (A-03) | SPEED toggle, opposite bar, ≥ 44 pt, 1x→2x→4x, shows value; also in Options | Select / View / Share / − | **Tab** | LOCKED |

## Rules
- **Godot/SDL:** `JOY_BUTTON_A` = bottom, `JOY_BUTTON_B` = right, `JOY_BUTTON_X` = left, `JOY_BUTTON_Y` = top (positional). Default map: CONFIRM = `JOY_BUTTON_A`, CANCEL = `JOY_BUTTON_B`; on a Nintendo-layout pad CONFIRM = `JOY_BUTTON_B` (right), CANCEL = `JOY_BUTTON_A`. The Options toggle swaps the two on any pad.
- **Glyphs** show the platform's own label for the physical button (Cross/Circle, A/B, etc.), following the swap toggle.
- **Esc** = CANCEL whenever anything is open (menu, list, target step, REVIEW); PAUSE only in the field with nothing open. In battle Esc never pauses.
- **Touch never needs a gamepad** (Pass 11 §6). Every battle flow completes with taps; BACK at every step. In REVIEW, CONFIRM also runs the round and CANCEL leaves review.
- **Mouse:** never required. Clicks map like taps; no hover-only UI.
- **Latency:** ≤ 1 frame input→action (Pass 11 §2). Touch rows fire on touch-up inside the same target (PROPOSAL).

## Open
- **K1 (conflict):** A/S = PAGE_L/PAGE_R collides with WASD movement (A = left, S = down) in the CL's current `input_bindings.gd`. Rec: arrows only for directions by default; WASD offered as an alternate preset that moves PAGE to Q/E.
- **P1:** the ruling doesn't name physical buttons for MENU and REPEAT on convention pads, or a MENU key. Rec: MENU = top face, REPEAT = left face (same positions as the SNES layout, so only CONFIRM/CANCEL differ between layouts); MENU key = C.
- **CL:** the current pad map (confirm = `JOY_BUTTON_B`, cancel = `JOY_BUTTON_A`) is the reverse of the LOCKED default for non-Nintendo pads; Nintendo-layout detection is needed (e.g. by SDL controller type / `Input.get_joy_name`), to be verified on device.
