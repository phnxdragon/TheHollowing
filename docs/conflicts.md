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

## CC-03 · RESOLVED · Pass 11 §5 (checkpoint scope after its boss)
- **Problem:** §5 says the checkpoint is "overwritten each time" and "a wipe offers WAKE AT
  CHECKPOINT or LOAD SAVE". It doesn't say whether the checkpoint survives after its boss is
  beaten. If it does, a wipe in a random fight hours later could wake the party before the
  previous boss, rolling back Hunger, flags and Mist tiles (L3776).
- **Options:** (a) the literal rule: a checkpoint is offered whenever one exists (built now);
  (b) clear the checkpoint when its boss is beaten, so a wipe elsewhere offers LOAD SAVE only;
  (c) keep it, but offer it only on a wipe in that boss's fight.
- **Rec:** (b). It's the classic behaviour, avoids surprise rollbacks, and is a one-line change in
  `GameSave.wipe_options()`.
- **Build impact:** none until M1 battle flow.
- **Ruling (SL, 2026-11-25; JP concurred; going into Pass 11):** (b). The checkpoint is cleared when its
  boss falls. **Built:** `GameSave.on_boss_defeated()`, with a test.

## CC-04 · RESOLVED · Pass 7 §1 / Pass 11 §4 (font glyph list)
- **Problem:** the font is locked as "mixed-case, about 90 glyphs, 8×8 fixed-width" (L632, L3755),
  but no glyph list is locked. The validator's charset check needs one.
- **Built:** printable ASCII minus `{`, `}` and `\` (92 glyphs). All 88 Ch 1 boxes pass.
  The `▼` prompt is a UI tile, not a text glyph.
- **Rec:** the SL locks the glyph list with the pixel-art lead when the font is drawn, and I swap it
  in (`TextFit.FONT_CHARSET`). Non-blocking.
- **Ruling (SL, 2026-11-25; going into Pass 11):** the 92-glyph ASCII set is the **locked** font set.
  `FONT_CHARSET` is marked locked. The SL is checking the bible text against it.
- **Amendment (SL, 2026-11-26, LOCKED in Pass 11):** the set is **93 glyphs**: the 92 plus the em dash
  (— U+2014), because 7 locked lines in Ch 2+ use it for interruptions. **Built:** `FONT_CHARSET`
  (93), with tests that it accepts — and still rejects other non-ASCII characters (en dash, … ,
  accented letters). The dev font's em-dash glyph is PLACEHOLDER art and needs final art.
  **Note:** at 00:14 PT the bible's Pass 11 §4 (L3760) still read "there is no em dash"; it's
  presumably mid-edit. I'm building to the SL's ruling.

## CC-05 · RESOLVED · Pass 11 §4 (token display-name length)
- **Problem:** the name-length table caps items, spells, companions and enemies at 8 (L3761), but
  says nothing about tokens. The locked text names "TAMAR TOKEN" (11 characters, L765). The TOKENS
  page needs a cap to lay out.
- **Options:** (a) tokens show their place name only ("TAMAR", ≤ 8) on lists, and the full name in
  boxes; (b) a token-name cap of 12 for lists.
- **Rec:** (a). It keeps the list column width the same as items. Non-blocking for M1 (one token).
- **Ruling (SL, 2026-11-25; going into Pass 11):** (a). Token names on lists are capped at 8 like items, and lists
  show the place name (TAMAR). **Built:** `tokens.csv` `list_name` (TAMAR), cap enforced in
  `tools/check_text.gd`. Line ref to follow once Pass 11 is updated (source cites CC-05 for now).
- **Amendment (SL, 2026-11-26, table LOCKED in Pass 11 §4 L3771-3783):** `data/magic/token_list_names.csv`
  (all `BIBLE`). Masters: FIRE, WATER, WIND, EARTH, ICE, BOLT, each with `ICON_MASTER_MARKER`
  (tile art is PLACEHOLDER, pixel-art brief, not M1). Gray tokens show GRAY. Lesser tokens: TAMAR,
  SEACAVES, SOLENNE. Retaken bell sites get rows when the bible names them; none are invented.
  `tokens.csv` links each token through `list_id`. The Ch 9 Vell bell target is CITYBELL
  (`data/text/target_names.csv`). CI runs `TextFit.check_name` (≤ 8 characters, FONT_CHARSET
  only) on every list, target, item, spell and enemy name. Placeholder count is back to 0.

## CC-06 · OPEN · Pass 7 §7 Ch 1 scene order vs §6 Bell Warden script (dusk order)
- Scene-order item 5: "the Ch 1 HP top-up and checkpoint, then the rest of Scene A, then the Warden".
- §6 Warden script: the top-up/checkpoint boxes come **after** Scene A's "Not to watch." and the walk to the bell.
- Built: the §6 script order (top-up + checkpoint immediately before the Warden), since the checkpoint has
  to be "just before Edric steps in" (Pass 11 §5). Ask: SL confirm which order is locked.

## CC-07 · OPEN · Item stack cap: Pass 9 / Pass 11 §5 "16 × 9" vs C2 ruling "stacks cap at 99"
- Pass 9 (LOCKED inventory limits 16 × 9 / 24 / 12) and Pass 11 §5 ("Items (16 kinds × 9)", "the inventory
  caps stay") say 9 per kind. The 2026-11-26 C2 ruling (decisions log) says item stacks cap at 99.
- Built: 99 (newest ruling, `data/ui/menu_rules.csv` ITEM_STACK_CAP), with the 2-digit count format.
  Ask: SL update Pass 9 / Pass 11 §5 or reverse the cap. Data-only change either way.

## Gaps from the 2026-11-26 rulings (listed, not filled)
- RESOLVED (P1): MENU key is C; pad MENU = top, REPEAT = left on every layout.
- RESOLVED (K1): paging on Q/E; arrows and WASD both move, no presets.
- C3 "field-only items (BEDROLL and similar)": built from Pass 9 text starting "Field only" (BEDROLL,
  CAMPKIT). WARDSALT (no battle effect) is not marked field-only in Pass 9; listed for SL.
- Pad layout detection: Nintendo layout is picked by controller name (Nintendo/Switch/Pro Controller/Joy-Con).
- Swap toggle applies to pad CONFIRM/CANCEL buttons only; keyboard keys are rebound individually.

## Ch 1 script 28×3 check (Brad LOCKED 2026-11-25)
- All 80 Ch 1 + Scene A boxes, the 8 Kesh whispers and 2 UI labels pass: ≤ 28 × 3, ≤ 4 boxes per
  speaker turn (tap/press pairs count once), charset, holds, Oru and whisper rules, tag and portrait
  rules. **No locked line fails, so nothing is filed.**

## Implementation notes (not conflicts; no spec change)
1. Godot viewport stretch could not draw native-res side bars or respect the iOS safe area.
   Replaced by the custom integer scaler (M1-08 groundwork; JP approved as Code Lead scope).
2. Optional 8:7 "CRT aspect" (Pass 11 §2) is a non-integer horizontal stretch; it will be an opt-in
   mode on the same scaler. Not built yet.
3. Vsync on + input lag ≤ 1 frame (Pass 11 §2): needs on-device measurement. Mitigation: input read
   at the start of each logic tick.
4. 30 fps battery saver (Pass 11 §2): render 30, logic stays 60 Hz (2 ticks/frame). Assumed; SL to confirm.

## First playable (M1-11 / M1-17 placeholder) — PLACEHOLDERs and missing rules (2026-11-26, listed, not filled)
Data PLACEHOLDERs (source `none`, all in data/): walk speed `WALK_FRAMES_PER_METATILE` 16; field sprite foot offset 8;
TAMAR_DEV map (layout, collision, NPC WELL_GIRL position, DEV_WARDEN trigger tile); DEV_START_DRAUGHTS 2;
TOLL_SLEEP_CHANCE_PCT 100; GLOW_ROUND_ALSO_STRIKES 0; PHYSICAL_ELEMENT none; ENEMY_CAN_CRIT 0; ENEMY_X/Y 40/48;
ACTION_SHOW_FRAMES 30; BACKDROP_GRAY_VALUE 128 (maps with no backdrop); Warden backdrop tamar_well_dusk rev 4
(4b coming); Warden tell/attack/hit ticks 6/16/12 and battle Edric non-idle ticks (art PROPOSALs approved as
placeholders); M40 PostReveal flag name `story:reveal_seen`; M40/M31/M30 mist-tile flag `battle:on_mist_tile`;
M20->M43 cut flag `cistern_last_room_bell` (cue rule BIBLE: bell strike, cistern last room; trigger name is ours).
Rules the bible does not give (stubbed, need SL):
1. Crit formula rounding: "5% + Luck ÷ 10%" implemented as integer `5 + luck/10`.
2. Battle message text (hit/miss/heal/TOLL/sleep lines): numbers only shown, no strings invented.
3. Lose path: the bible's WAKE AT CHECKPOINT (Pass 11 §5, A-01 top-up) is not wired; the first playable returns to
   the field after M41.
4. Result pacing: the screen holds until the M40/M41 jingle ends (M41 = 16.9 s); no skip rule exists.
5. Does the Warden strike on its glow round? (stubbed: no.) TOLL hit chance (stubbed: always sleeps).
6. Enemy crits (stubbed: none). Element of plain physical attacks (stubbed: none, x1).
7. Enemy sprite position on the battle screen (stubbed 40,48; UI/UX R3 covers only party frames).
8. NPC field sprite art (WELL_GIRL is a gray box).
