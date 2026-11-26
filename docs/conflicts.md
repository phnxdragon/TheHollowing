# Constraint conflicts (mirror of everything filed to SL, JP copied)

Format: ID · status · bible section · problem · options · Code Lead rec · ruling.
Status: OPEN (filed, waiting on SL/Brad) or RESOLVED (ruled; ruling cited).

## CC-01 · RESOLVED · Pass 11 §6 (thumb-side column) / §2 (safe area)
- **Problem:** 6 thumb rows of 56 pt + 8 pt gaps = 376 pt; the iPhone 15/16 landscape safe height is 373 pt.
- **Rec:** 5 battle rows + 1 smaller footer row on phones.
- **Ruling (SL, Brad-delegated technical authority, 2026-11-25; JP concurred; in bible Pass 11 §6):**
  5 rows ≥ 56 pt, 8 pt gaps, one 44 pt footer (PAGE_L, PAGE_R, Back), 364 pt total. Confirm is a
  second tap on the highlighted item. "Dynamic Island" text → "both side insets". Scale is computed
  from the live safe area. Display Zoom unsupported for M1.
- **Built:** `src/display/thumb_bar_layout.gd`, `src/display/integer_scaler.gd` (M1-08 groundwork).
- **Note (not a conflict):** iPhone 16 Pro at ×5 leaves 161 pt side bars. The footer (3 × 44 pt +
  2 × 8 pt gaps + 8 pt gap to the image) needs 156 pt, so it fits with 5 pt to spare. No outer margin
  is used: the bar's outer edge is already the safe-area edge.

## CC-02 · RESOLVED · Pass 11 §1–2 (lead device)
- **Problem:** the bible named two different lead iPhones (15/16 class vs iPhone 11 class on the min-spec line).
- **Rec:** iPhone 15/16 class = lead device; iPhone 11 class = 60 fps floor.
- **Ruling (SL, 2026-11-25; in bible Pass 11 §2):** as recommended; "(the lead)" removed from the min-spec line.

## CC-03 · OPEN · Pass 11 §5 (checkpoint scope after its boss)
- **Problem:** §5 says the checkpoint is "overwritten each time" and "a wipe offers WAKE AT
  CHECKPOINT or LOAD SAVE". It doesn't say whether the checkpoint survives after its boss is
  beaten. If it does, a wipe in a random fight hours later could wake the party before the
  previous boss, rolling back Hunger, flags and Mist tiles (L3776).
- **Options:** (a) the literal rule: a checkpoint is offered whenever one exists (built now);
  (b) clear the checkpoint when its boss is beaten, so a wipe elsewhere offers LOAD SAVE only;
  (c) keep it, but offer it only on a wipe in that boss's fight.
- **Rec:** (b). It's the classic behaviour, avoids surprise rollbacks, and is a one-line change in
  `GameSave.wipe_options()`.
- **Build impact:** none until M1 battle flow. Default (a) is in place.

## Implementation notes (not conflicts; no spec change)
1. Godot viewport stretch could not draw native-res side bars or respect the iOS safe area.
   Replaced by the custom integer scaler (M1-08 groundwork; JP approved as Code Lead scope).
2. Optional 8:7 "CRT aspect" (Pass 11 §2) is a non-integer horizontal stretch; it will be an opt-in
   mode on the same scaler. Not built yet.
3. Vsync on + input lag ≤ 1 frame (Pass 11 §2): needs on-device measurement. Mitigation: input read
   at the start of each logic tick.
4. 30 fps battery saver (Pass 11 §2): render 30, logic stays 60 Hz (2 ticks/frame). Assumed; SL to confirm.
