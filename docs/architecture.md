# Architecture (M0)

- Boot: `src/core/boot.tscn` shows a 256×224 indexed test pattern. `-- --boot-check` reports
  viewport/window/scale/fps and quits.
- Display (M1-08 groundwork, Pass 11 §2, CC-01): Godot stretch is **disabled**. The game renders
  into a 256×224 `SubViewport` (`Display/World` in `boot.tscn`), drawn nearest-neighbour by
  `GameDisplay` at the largest whole-number scale that fits the live safe area
  (`DisplayServer.get_display_safe_area()` on mobile, full window on PC), centred, with a tinted
  letterbox. `LeftBar`/`RightBar` are native-res Controls for touch UI. Math: `IntegerScaler`,
  `ThumbBarLayout` (pure, unit-tested). Default window 1024×896 (×4), `sensor_landscape`.
- Timing: `physics_ticks_per_second=60`, `max_fps=60`, vsync on. Logic in `_physics_process`
  (GameClock). `FixedStep` (pure, integer µs×60 accumulator) is available for headless use.
- RNG: `Pcg32` (pure, reference-vector tested). GameRng holds the one per-run generator;
  `-- --seed=N` fixes the seed.
- Input (M0-09, Pass 11 §6): devices → abstract actions only (up/down/left/right, confirm,
  cancel, menu, page_l, page_r, pause) + `GameInput.pointer_select(index)` for tapped rows.
  `InputBindings` (pure): keyboard + gamepad defaults (SNES physical positions: right face =
  CONFIRM, bottom = CANCEL, top = MENU, left unused, L/R page, Start pause), rebinding with
  no double binds, stored in the non-synced settings file (`SettingsStore`,
  `user://local/settings.json`). `TouchLayer` (native-res, in the side bars): FIELD = D-pad
  left + A/B/MENU right; MENU = `ThumbColumn` (5 rows + footer on phones per CC-01, second tap
  on the highlighted row = CONFIRM, footer PAGE_L/PAGE_R/BACK); TEXT = tap anywhere to advance,
  hold to speed up. Left-hand option mirrors the bars. PC touch emulation:
  `emulate_touch_from_mouse=true`; `-- --touch-ui[=menu|text]` shows the layer on PC.
  `GameInput.input_kind` (&"touch"/&"press") picks `· touch`/`· press` text variants.
  CI test greps src/ui, src/battle, src/field for any device API.
- Save (M0-09, Pass 11 §5): `GameSave` autoload (src/save/) over a `SaveBackend` interface
  (`LocalSaveBackend` now, `ICloudSaveBackend` stub). See docs/save-format.md.
- Audio: stub.
- Data: `CsvTable` → `DataValidator` against `Schemas`. Text fit: `TextFit` (full 28×3 validator, see
  src/ui/text_fit.gd header) + `BoxLayout` (Pass 11 §4 portrait layout).
- Tests: `tests/run_tests.gd`, plain GDScript (no addons), `tests/unit/test_*.gd`.
- CI (`.github/workflows/ci.yml`): `checks-and-windows-export` (Linux: everything in
  `tools/ci.sh`) → `windows-smoke` (windows-latest: launches the exported `Hollowing.exe
  -- --boot-check --boot-report=… --screenshot=…`, retries on ANGLE if GL is missing, and uploads
  `boot.log`, `godot.log` and `boot.png`). This is the M0 Windows exit proof. It runs once the repo
  is pushed (M0-11). fps isn't gated on hosted runners, which have no GPU.

## Text engine (M1-09)
- `src/text/text_box_model.gd` (pure): plays strings_en rows. 2 frames/char crawl, held CANCEL
  speeds it up, CONFIRM advances, hold boxes time out and can't be skipped, auto (whisper) boxes
  dismiss after 90 frames, choice boxes use the second-tap rule, and tutorial pairs are picked by
  `GameInput.input_kind` when the pair is reached. {HERO}/{CONFIRM} substitution. Modal (R4).
- `text_box_view.gd` draws at the locked Pass 11 §4 layout (dev chrome and PLACEHOLDER portraits).
- `naming_model.gd` / `naming_view.gd`: 93-glyph grid + BACK/END, cap 5, default EDRIC.
- `text_runner.gd` feeds GameInput actions into the model each physics tick.
- Dev check: `godot --path . -- --boot-check --demo=text:<scene> --world-shot=out.png`.
