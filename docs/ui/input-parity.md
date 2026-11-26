# Input parity: abstract actions × touch / gamepad / keyboard

Bible (md5 942aaebd, 4301 lines; cited by Pass and §): Pass 11 §6 (incl. A-03) (abstract actions; SNES-style gamepad table; rebindable; no mouse required; touch layouts; M1-07 rulings), Pass 11 §2 (input latency ≤ 1 frame). Status per cell: **LOCKED** = in the bible; **CL** = the Code Lead's current default in `src/input/input_bindings.gd` (an implementation choice, i.e. PROPOSAL until the SL/Brad lock it); **PROPOSAL** = UI/UX Lead. Glyphs per platform are gap G5 (open), so this table names **physical positions**, not glyphs.

Gamepad positions use SNES names: A = right (east) face button, B = bottom (south), X = top (north), Y = left (west). In Godot/SDL naming that's A→`JOY_BUTTON_B`, B→`JOY_BUTTON_A`, X→`JOY_BUTTON_Y`, Y→`JOY_BUTTON_X`, matching the CL's code.

| Action | Touch (phone) | Gamepad (SNES layout) | Keyboard | Status |
|---|---|---|---|---|
| UP / DOWN / LEFT / RIGHT | Field: virtual D-pad in the left bar (LOCKED). Menus/battle: tapping a row moves the cursor to it (LOCKED: every item tappable) | D-pad (CL), left stick (CL) | Arrows + WASD (CL) | touch LOCKED; pad/keys CL |
| CONFIRM | Tap the highlighted row/target (LOCKED, CC-01 + Q1). Field: A button, right bar (LOCKED). Text: tap anywhere (LOCKED); modal boxes consume the tap (R4, LOCKED) | A (LOCKED) | Z, Space (CL) | LOCKED / CL |
| CANCEL | Footer BACK (LOCKED, CC-01). Field: B button (LOCKED). Text: hold anywhere = speed up, never skips hold boxes (LOCKED) | B; hold B = speed text, never skips holds (LOCKED) | X, Backspace (CL) | LOCKED / CL |
| MENU | Field: MENU button, right bar (LOCKED) | X (LOCKED) | C (CL) | LOCKED / CL |
| PAGE_L / PAGE_R | Footer PAGE_L / PAGE_R (LOCKED, CC-01); greyed when there's no other page (PROPOSAL) | L / R (LOCKED) | Q / E (CL) | LOCKED / CL |
| PAUSE | App backgrounded/interrupted = pause + suspend save (LOCKED, Pass 11 §2). On-screen pause control: not yet placed (PROPOSAL needed for the field HUD sheet) | Start (LOCKED) | Enter, Esc (CL) | LOCKED / CL; touch gap |
| — (unused) | — | Y and Select are unused outside battle in v1 (LOCKED) | — | LOCKED |
| REPEAT (A-03) | REPEAT button, opposite side bar, ≥ 56 pt; tap at command entry = fill REVIEW queue; tap REPEAT ✓ again = run round; greyed on round 1 / after a party change (LOCKED, Pass 11 §6) | **Y** at command entry (LOCKED) | R (CL to add; rebindable, PROPOSAL) | LOCKED / key PROPOSAL |
| SPEED (A-03) | SPEED toggle, opposite side bar, ≥ 44 pt, cycles 1x→2x→4x, shows value; also in Options (LOCKED, Pass 11 §6) | **Select** (LOCKED) | F (CL to add; rebindable, PROPOSAL) | LOCKED / key PROPOSAL |

## Notes
- **Touch never needs a gamepad** (Pass 11 §6). Every battle flow completes with taps: command → (list) → target → confirm, BACK at every step.
- **Keyboard defaults are all CL/PROPOSAL.** The bible locks only "fully rebindable". Flag for SL: Enter = PAUSE (CL) is unusual on PC, where players expect Enter = confirm. Rec: Enter = CONFIRM, Esc = PAUSE.
- **Xbox-layout pads:** SNES positions mean Xbox **B (east) = CONFIRM** and **A (south) = CANCEL**, the reverse of Xbox convention. That's G5 territory: glyph rules must show the position's glyph, and the SL may want a "Confirm on south button" option. PROPOSAL; not a lock.
- **REPEAT/SPEED** are abstract actions in Pass 11 §6 (added by A-03). In REVIEW, CONFIRM also runs the round and CANCEL leaves review (same as the footer BACK).
- **Mouse:** never required (Pass 11 §6). If present, clicks map like taps; no hover-only UI.
- **Latency:** every path is ≤ 1 frame from input to the action (Pass 11 §2); touch rows fire on touch-up inside the same target (PROPOSAL; standard iOS behaviour, lets a thumb slide off to abort).
