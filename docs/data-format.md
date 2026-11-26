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
- M0 skeleton: stat/item/magic/map tables carry only `id,status,source` and no rows.
  Value columns are added when each Pass 12 section is transcribed (with line refs).
- Text: `strings_en.csv` = `key,speaker,text,status,source`; `whispers_en.csv` =
  `key,text,status,source`. Line break = `\n`; box break = `{BOX}`.
