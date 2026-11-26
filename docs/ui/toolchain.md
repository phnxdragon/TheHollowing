# UI/UX toolchain (M1-07; re-checked 2026-11-26 12:35 AM PT, shared box)

| Tool | Status | Use |
|---|---|---|
| python3 3.13.5 (stdlib only for every CI script) | installed | `ui_model.py`, generators, `check_layout.py`, `test_check_layout.py` |
| rsvg-convert 2.60.0 (librsvg2-bin) | installed | SVG → PNG at 2× (generation only; not needed by CI) |
| ImageMagick 7.1.1, xmllint | installed | previews, well-formedness |
| lxml, svgwrite, cairosvg, Pillow | installed but **not used by CI scripts** | — |
| Godot 4.7.2-stable (`/home/box/tools/godot-4.7.2/godot`) | installed (CL's pin) | later: mock scenes through `IntegerScaler` / `ThumbBarLayout` |
| Inkscape / Figma | none | not needed; Figma needs Brad if wanted |
| Physical iPhone / TestFlight | none | Brad / QC: safe-area readout (R1), feel, miss rate |

## Pipeline (run from the repo root)
1. `python3 docs/ui/tools/gen_sheets.py`: device sheets `docs/ui/layouts/*.svg` + screens `docs/ui/screens/*.svg` (+ PNG; `--no-png` skips rsvg).
2. `python3 docs/ui/tools/gen_specs.py`: `docs/ui/spec/battle.md`, `devices.md`, `layout-schema.example.json`.
3. **CI:** `python3 docs/ui/tools/check_layout.py -q` (exit 1 on any rule failure) and `python3 docs/ui/tools/test_check_layout.py` (clean sheets pass; deliberate corruptions must fail). Both stdlib only, no PNG needed.

Single source: `docs/ui/tools/ui_model.py` (mirrors `src/display/integer_scaler.gd` + `thumb_bar_layout.gd`). The checker deliberately does **not** import the model: it reads the SVG's `data-*` attributes and carries its own expected insets, so a model bug can't pass itself.
