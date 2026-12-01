# Save format (M0-09, bible Pass 11 §5)

| File | Dir | Synced | Written | Notes |
|---|---|---|---|---|
| `slot_NNN.json` | `user://saves/` | yes (cloud) | at shrines only | unlimited (UI shows 99), one self-contained file per slot |
| `suspend.json` | `user://local/` | no | quit / background / kill | deleted the moment it is loaded |
| `checkpoint.json` | `user://local/` | no | room before each boss | overwritten each time; restore only (no healing); rules in `data/maps/checkpoints.csv` |
| `settings.json` | `user://local/` | no | on change | bindings, handedness, text speed, aspect, volume, device id, last-synced counters |

- **Envelope:** `{"format":"HOLLOWING_SAVE","checksum":"sha256:<hex of body>","body":"<json text>"}`.
  The body is stored as an exact string so the checksum is byte-stable.
- **Body:** `{"header": {...}, "data": {...}}`, keys sorted.
- **Header:** `format_version`, `utc_timestamp` (ISO-8601, `Z`), `playtime_frames` (60/s),
  `save_counter` (monotonic; a new M1 shrine slot takes global max+1), `device_id`, `kind` (manual/suspend/checkpoint), `location`
  (map id, for the conflict picker).
- **Data:** keys in `SaveState.REQUIRED_KEYS` (Pass 11 §5 "What's saved"), including `facing` (13:20 PT). Integers only (facing is a string). No paths,
  no device data.
- **RNG (SG-22):** shrine slots and checkpoints store `_rng` as four uint32 parts
  `[state_hi, state_lo, inc_hi, inc_lo]`. After a load the stream continues exactly.
  Older files without `_rng` still load; the current generator is left as-is.
- **Atomic writes:** temp file + rename (`AtomicFile`).
- **Conflicts:** `SaveConflict.classify(local, remote, last_synced)`. If both sides saved since the
  last sync, or the counters match but the content differs, the player picks (by playtime and
  location). Nothing is overwritten silently.
- **Migrations:** each format bump adds a `SaveMigrations` step and a golden fixture
  `tests/fixtures/golden_save_v<N>.json`. `test_save.gd` fails if either is missing.
  Generate a fixture with `tools/make_golden_save.gd` only when bumping. Never regenerate an old one.
- **Backends:** `LocalSaveBackend` now. `ICloudSaveBackend` is a stub with the same interface.
  Godot has no built-in iCloud API, so it needs an iOS plugin built on the Mac path (blocked: M0-07/07b).
- **Implementation choices (no spec change):** the suspend and checkpoint files stay on the device.
  A synced suspend could be loaded on two devices, which breaks the "can't load twice" rule. The
  checkpoint belongs to the run in progress. Settings appear in §5's "What's saved" list, but the
  binding cloud rule keeps them in the separate non-synced file.
