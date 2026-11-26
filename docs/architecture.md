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
- Input: GameInput registers abstract actions (up/down/left/right, confirm, cancel, menu,
  page_l, page_r, pause). Gamepad/touch/rebinding: M0 task 3.
- Save/Audio: stubs. Save backend: M0 task 3.
- Data: `CsvTable` → `DataValidator` against `Schemas`. Text fit: `TextFit` (minimal 28×3).
- Tests: `tests/run_tests.gd`, plain GDScript (no addons), `tests/unit/test_*.gd`.
