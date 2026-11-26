# data/ format (Code Lead owns formats; Story Lead owns values)

- CSV, UTF-8, header row, one row per record. Godot import is disabled per file
  (`*.csv.import` with `importer="keep"`) so files ship as raw CSV.
- Every table is registered in `src/data/schemas.gd` (key column + required columns).
  An unregistered CSV under `data/` fails CI.
- Every row has `status` and `source`:
  - `BIBLE`: value from a locked section; `source` must contain a bible line ref (`L2848`).
  - `PLACEHOLDER`: `source` is `none` or `Pass12-PROPOSED Lnnn`.
- Text keys starting `PLACEHOLDER_` count as placeholders.
- Blank required cells fail (no silent defaults).
- Every header column is required (blank fails). `none` = the bible says there is none;
  `n/a` = the bible does not state it for this row.
- Decimal rates are stored ×10 as integers (`str_rate10=13` for 1.3); percentages as integers
  (`XP_MULT_PCT=100`). All math is integer (Pass 11 §7, Pass 12 "round down at every step").
- Line refs are to `/workspace/jrpg/game-bible.md` as of 2026-11-25 (4,202 lines). `log Lnnn` =
  Decisions log entry.
- **Ch 1 transcription (M1-02/03/04, Pass 12 LOCKED):** characters (growth lines), growth
  (the bible's level checkpoints, used by tests to verify the formulas), xp_curve, enemies (Ch 1 +
  Warden), formations, encounters (rate ÷ 256, 8 grace steps), rules (Pass 12 §2–4 constants),
  inflation (Pass 9 §8; drops inflate, Brad C4), start (Edric's gear + 50 G), items/gear/shops
  (Ch 1 rows), spell_power, spells (STONE/BRACE), token_tiers, tokens (TAMAR), magic_rules,
  location_order (D-SL2), audio/location_music (cistern = M20, D-SL3), maps/checkpoints.
- **Later chapters:** Pass 12 §6 per-enemy lines are TBD in the bible. No rows are added for
  them (they'd be placeholders that block M1 exit for content outside M1). They come in when the
  SL writes and locks them.
- `tests/unit/test_data_ch1.gd` recomputes the bible's worked tables from its formulas (growth
  checkpoints, XP totals, enemy XP and geld, inflation, the Warden check). A failure means a
  transcription error or a bible inconsistency, to be filed and never "fixed" in data.
- Text: one row per **box**. `strings_en.csv` =
  `key,scene,beat,speaker,portrait,border,input,mode,speed,text,status,source`.
  - `beat`: boxes that play back to back with no player control in between (the 4-box check runs per beat).
  - `speaker`: the tag in the box's top border (`{HERO}` shows the chosen name). It's blank for Oru
    and whispers (no name, L678).
  - `portrait`: 1/0. `border`: white/broken. `input`: any/touch/press (only one of a tap/press pair
    shows, L1071).
  - `mode`: normal/hold/auto/choice/label. `hold` = a silent box with blank text that can't be
    skipped; `auto` = a whisper that auto-dismisses after 90 frames; `choice` ends a speaker turn.
  - `speed`: default/slow (Oru is always Slow, L679).
  - Line break is `\n`. Tokens: `{HERO}` = 5 characters, `{CONFIRM}` = 3 (L1070).
- `whispers_en.csv` = `key,region,phase,mimic,text,status,source`.
- The Ch 1 text is generated verbatim from the bible by `tools/transcribe/ch1_script.py`. Re-run it
  only for an SL polish edit. Never hand-edit locked text.

## Line refs when the bible moves
`source` refs are line numbers in `/workspace/jrpg/game-bible.md`. When the Story Lead's edits
shift lines, run `tools/transcribe/refresh_refs.py OLD_BIBLE NEW_BIBLE --write`. It finds each
cited line's exact text in the new bible and rewrites the number only. Values are never touched,
and anything it can't find is reported, not guessed. The code lead keeps the last ref base outside
the repo in `/workspace/jrpg/code-lead-notes/bible-refbase.md`. Last refresh: bible md5 2199c6e6
(2026-11-26 00:2x PT), 132 refs moved, 0 problems.

## Citation style (from 2026-11-26)
New rows cite the bible by Pass and §, with the line number only as a hint, e.g.
`Pass11 §6 M1-07 rulings (hint L3854)`. The validator needs at least one `Lnnn` hint, and
`refresh_refs.py` keeps the hints current. Older rows still cite `PassN Lnnn` and get Pass/§ when next
touched. Last refresh: bible md5 0b9e8954 (4,248 lines), 134 hints moved, 0 problems.
