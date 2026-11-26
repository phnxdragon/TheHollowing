# Architecture (M0)

- Boot: `src/core/boot.tscn` shows a 256×224 indexed test pattern. `-- --boot-check` reports
  viewport/window/scale/fps and quits.
- Display: viewport 256×224, `stretch/mode=viewport`, `aspect=keep`, `scale_mode=integer`,
  nearest filtering, pixel snap, window override 1024×896 (×4 @1080p), `sensor_landscape`.
- Timing: `physics_ticks_per_second=60`, `max_fps=60`, vsync on. Logic in `_physics_process`
  (GameClock). `FixedStep` (pure, integer µs×60 accumulator) is available for headless use.
- RNG: `Pcg32` (pure, reference-vector tested). GameRng holds the one per-run generator;
  `-- --seed=N` fixes the seed.
- Input: GameInput registers abstract actions (up/down/left/right, confirm, cancel, menu,
  page_l, page_r, pause). Gamepad/touch/rebinding: M0 task 3.
- Save/Audio: stubs. Save backend: M0 task 3.
- Data: `CsvTable` → `DataValidator` against `Schemas`. Text fit: `TextFit` (minimal 28×3).
- Tests: `tests/run_tests.gd`, plain GDScript (no addons), `tests/unit/test_*.gd`.
