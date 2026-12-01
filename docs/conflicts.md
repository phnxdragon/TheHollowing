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

## First playable (M1-11 / M1-17 placeholder) — PLACEHOLDERs and rulings (updated 2026-11-26, bible 4a6f091c)
Items 1–8 below were RULED by the SL (decisions log L4362, pacing amendment L4363) and are now data + tests
(`data/battle/battle_rules.csv`, `battle_messages.csv`, `formation_slots.csv`; `tests/unit/test_battle_rulings.gd`).
Still PLACEHOLDER (source `none` unless noted): walk speed `WALK_FRAMES_PER_METATILE` 16; field sprite foot offset 8;
`NPC_WALK_TICKS_PER_FRAME` 16 (L4364 (e); Edric stays 8); TAMAR_DEV map (layout, collision, NPC positions, Warden walk-up trigger
trigger tile); DEV_START_DRAUGHTS 2;
ACTION_SHOW_FRAMES 30 (now per message box); BACKDROP_GRAY_VALUE 128; `JINGLE_FADE_OUT_MS` 500 (SL value, marked
PLACEHOLDER in L4363/L4364 (b)); `BATTLE_MUSIC_FADE_OUT_MS` 250 (G-03); battle message box (8,8,144,32) (G-04, UI/UX confirmed);
Warden tell/attack/hit ticks 6/16/12 and battle Edric non-idle ticks; M40 PostReveal flag
`story:reveal_seen`; mist-tile flag `battle:on_mist_tile`; M20->M43 cut flag `cistern_last_room_bell`; M43
`tile_gray_sync` (music_rules.csv `M43_TILE_GRAY_SYNC`, until the tile system ships); amb_wind_gone fades 1.0 s / gain
0.0 dB (in its .sfx.json, read at runtime).
1. Crit — RULED (L4362 (1)): permille 50 + Luck + 10 × gear crit%, rand(0..999), ⌊dmg × 3 ÷ 2⌋ at step 3. Lv 3 Edric 57.
   Gear crit% is read from the gear `effect` text ("Crit +10%"); no M1 gear has one.
2. Messages — RULED (L4362 (2), G-01 at L4365, L4368, L4370 / L4371): actor / command
   (EDRIC / ATTACK, EDRIC / DRAUGHT, WARDEN / TOLL); a heal pops its number like damage (no "+").
   DRAUGHT is in battle_messages.csv (CMD_ITEM).
   G-04 / QC-003 (L4365, UI/UX confirmed): the battle message box is (8,8,144,32) PLACEHOLDER in
   battle_rules.csv, never covering a party sprite (x ≥ 208) or a pop; enemy slots start at y ≥ 48.
   `BattleView.layout_errors()` is a CI data check.
   L4368 / L4370 (bible 35b6a382, abfd562a, be96b31b): battle boxes carry **no portraits**. The
   rule covers character speech only. Mid-fight speech is the battle message box with the speaker
   name on line 1 and up to 16 characters on line 2 (OTTILIE / "Hit the silence!", 16 chars,
   pending Brad's veto of the Pass 8 line; L4370 / L4371). SYSTEM tutorial boxes stay in the
   modal 28×3 box, with no portrait, even during the tutorial fight. Portrait dialogue is
   field-only: Tobin's "Rats in the grain sacks." is a field portrait box at the grain wagon
   (`ch1_grain_wagon`) just before fight 1. `BattleText.battle_text_errors()` is a CI text check
   (`tools/check_text.gd`) that fails any battle box carrying a portrait, any stale "Hit between
   / the tolls!" battle row, and any character-speech row left in a mid-fight 28×3 scene. There
   is no Warden-vs-portrait-window check. The Warden stays at (48,64).
   Field portraits for the six Ch 1 party speakers are imported (M1-06, SL QA 11:14 PT,
   bible md5 0ab19391): Edric rev d, Tobin rev d, Nell, Orrin rev b, Sefa rev b, Ottilie
   rev b. `TextBoxView` draws the 40×48 sheet in the portrait window. Speakers with no
   sheet (Hesper, Sable, Ferrin, Elin, Father) still use the gray-box 40×48 PLACEHOLDER
   frame (Pass 7 / L633).
3. Loss — RULED (L4362 (3)): M41, then WAKE AT CHECKPOINT / LOAD SAVE (strings SYS_WIPE_*).
   **M1 BUG (open):** neither option is wired; both return to the field (allowed for the first playable only).
4. Result pacing — RULED (L4362 (4) amended by L4363, L4364 (a)(b), G-02/G-03 at L4365): victory input after
   `VICTORY_INPUT_AFTER_MS` 3000 from the M40 cue start (tap-anywhere or CONFIRM). Game over options + input after
   `GAME_OVER_INPUT_AFTER_MS` 4000 (M41's first bar line): no tap-anywhere; WAKE AT CHECKPOINT and LOAD SAVE are
   side-bar rows 1 and 2 (188.33×56 pt on iPhone 15, same as battle command rows, 8 pt gap; TOUCH_ROW_PT / TOUCH_GAP_PT
   in data). Tap on the highlighted row confirms, tap on the other row moves the highlight, taps elsewhere do nothing.
   Both rows are inactive until the gate. G-03: as the last combatant falls, battle music fades over
   `BATTLE_MUSIC_FADE_OUT_MS` 250 (PLACEHOLDER), then M40/M41 starts; Hush stays the only hard cut. On advance the
   jingle fades over `JINGLE_FADE_OUT_MS` 500 (PLACEHOLDER), then the field and its cue start.
   Victory is two boxes (VICTORY, then 135 XP / 90 GELD); the first CONFIRM after the gate shows the second, the next
   advances.
5. Warden pattern — RULED (L4362 (5)): glow is the whole action on rounds 3/6/9; it acts last the next round; Edric
   damage that round = THE TOLL BREAKS. and no Warden turn; else TOLL (no hit roll, 0 damage, sleep 100%, 2 rounds,
   a hit wakes).
6. Enemy crits / physical element — RULED (L4362 (6)): none / non-elemental.
7. Enemy placement — RULED (L4362 (7), L4363, QC-002 UI/UX, L4368): Warden stays at (48,64); no
   backdrop rev. Tap target is its 64×64 frame with no padding (formation_slots.csv). The hit
   rect is live only during the enemy target step: tap on the highlighted target = CONFIRM, tap
   on an unhighlighted target moves the highlight, taps outside the target step are ignored.
   **Gap (SL/UI-UX):** slot positions for the 13 regular formations (ROAD_*, CIST1_*, CIST2_*);
   no rows yet, a formation without rows errors loudly. Not needed for the first playable.
8. NPC sprites — RULED (L4362 (8), L4363, L4364, L4367, L4372): 16×24, own 16-color palette.
   Townsman imported (CLEARED, L4364 (c)), with the 3 approved swaps (old-man indigo included),
   hash-locked. The camel trader swap stays authored for later towns but is **not** on Tamar by
   day. Townswoman rev b imported (CLEARED, L4367, bible f6e8b7ee): no swaps; mid-dark clay
   dress; rev a was not imported. Child imported (CLEARED, L4367): child_girl is the default
   sheet (Mira, the well girl / WELL_GIRL) and child_child is the swap.
   Tamar by day (TAMAR_DEV, L4372, bible 4a6f091c) is 8 palettes: Edric, stall keeper, old man,
   townswoman, child, girl, Tally guard, Precentor. No pilgrim, no Tally hand, no camel trader.
   The Tally guard sheet is imported (CLEARED, L4374, bible 5f596d65): tally + tally_guard
   swap, posted at the well approach [10,10]. His two Fresh lines play in order on beat
   `ch1_tamar_5` (the second is the moved camel-trader box: "Counted the camels twice. /
   Came up one short. / Nobody's missing one."). The Precentor sheet is imported
   (CLEARED, rev b, L4374, bible 5f596d65) and stationed at the well [11,9] all day
   (beat `ch1_cistern_job_1`).
   NPC walk 16 ticks/frame is PLACEHOLDER in `field_rules.csv` (L4364 (e)); Edric stays 8.
   Sprite palette cap: `tools/check_data.gd` fails any map over 8 unique sprite palettes incl.
   Edric (unchanged).

## M1-22 music batch 2 (2026-11-26) — gaps
- M20 rev 2b: imported from the handoff `M20/` root as PLACEHOLDER (status REVIEW, no hash-lock); L4347 says the
  hash-lock waits on Brad/QC's iPhone-speaker check.
- Title, naming, road and shrine scenes are not built: their cue placements are rows in
  `data/audio/music_placements.csv` and tested as music-state logic (`tests/unit/test_music_batch2.gd`). Event names
  (`screen:title`, `back:naming`, `scene_header:ch1_shrine_scene_a`, `map_kind:save_point`, `modal:*`, `resume:*`)
  are ours; save-point maps need `data/maps/map_kinds.csv` rows when they exist (only `broken_shrine` now).
- "Whispers don't duck the wind": there is no whisper duck anywhere (music or SFX) in the bible; `whisper_shown()` is a
  no-op hook. If a music duck under whispers is wanted, it needs a rule.
- M43 `tile_gray_sync` emits every `drop_points_48k` key (voice drops plus `breath_only_from`, `silence_from`,
  `toll`); which keys gray tiles is for the tile system spec.
