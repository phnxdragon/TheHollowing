# The Hollowing

Godot **4.7.2-stable**, GDScript only. Bible Pass 11 binds. See `docs/`.

- Run local CI: `tools/ci.sh` (add `--m1-exit` to fail on placeholders).
- Boot check: `godot --path . -- --boot-check` (prints viewport, window, scale, fps).
- Windows export: `exports/windows/Hollowing.exe` (gitignored, rebuilt by CI).
- iOS: `tools/ios/export_ios.sh` — **BLOCKED** (M0-07 Apple account, M0-07b Mac path; owner Brad).

Layout: `src/{core,input,ui,field,battle,audio,data,debug}`, `data/{stats,items,magic,text,maps}`
(values owned by Story Lead; every row has status + source), `assets/`, `tests/`, `tools/`, `docs/`.
Branching: `main` releasable; `feat/<tracker-id>-<slug>`; tag sent builds `m<milestone>-<yyyymmdd>-<n>`.
Autoloads (only): GameClock, GameRng, GameInput, GameSave, GameAudio.
