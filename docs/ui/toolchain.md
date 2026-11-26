# UI/UX toolchain (M1-07, checked 2026-11-26 12:14 AM PT on the shared box)

| Tool | Status | Use |
|---|---|---|
| python3 3.13.5 | installed | generators + rule check |
| lxml 6.1.3, Pillow 13.0.0, numpy | installed | SVG parse (check), raster utils |
| svgwrite 1.4.3, cairosvg 2.9.1 | **installed now** (pip, system) | optional; generators write SVG directly |
| rsvg-convert 2.60.0 (librsvg2-bin) | **installed now** (apt) | SVG → PNG (`-z 3` = device px) |
| ImageMagick 7.1.1-43 | **installed now** (apt) | crops, previews, `identify` |
| xmllint (libxml2-utils) | **installed now** (apt) | SVG well-formedness |
| Godot 4.7.2-stable (`/home/box/tools/godot-4.7.2/godot`) | installed (CL's pin) | later: mock scenes using the CL's `IntegerScaler`/`ThumbBarLayout` with `override_safe` |
| node 24 / npm 11 | installed | not needed yet |
| Inkscape | not installed | not needed (rsvg is enough) |
| Figma | no access | needs Brad (account/file invite) if wanted; not required |
| Physical iPhone / TestFlight | none | needs Brad/QC: safe-area readout, feel, miss rate |

## Pipeline
`python3 docs/ui/tools/gen_battle_layout.py` (SVG + PNG) → `python3 docs/ui/tools/gen_battle_spec.py` (spec md) → `python3 docs/ui/tools/check_layout.py` (exit 1 on any rule failure).
Single source: `docs/ui/tools/battle_layout_model.py` (mirrors `src/display/integer_scaler.gd` + `thumb_bar_layout.gd` math).
