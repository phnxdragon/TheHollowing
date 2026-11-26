# Repo audio index (Code Lead). What is imported, from where, and whether it is hash-locked.

Status data: `data/audio/cues.csv`. Hash lock: `assets/audio/import_manifest.md5` (checked in CI and by
`tests/unit/test_audio.gd`). Source: `/workspace/jrpg/handoff/composer/assets/audio/` (read only).
Never imported: `M*_mix.ogg` (review only), `reference/`, `rev2/`, `audio-src/`, the archive, M20 rev 1
(`handoff/composer/M20/rev1/`), and any cue not cleared by the Story Lead.

| Cue | Rev | Stems | Samples (48 kHz stereo) | Status | Hash-locked |
|---|---|---|---|---|---|
| M10 Kesh | rev 2b (V3 from `handoff/composer/rev2b/`) | V1, V1_fading, V2–V7 | 1,329,264 | CLEARED | yes |
| M16 Hearth | rev 1 | V1, V1_fading, V2, V3 | 1,843,200 | CLEARED | yes |
| M30 Hired Steel | rev 1 | V1–V5 (V5 = kick/timpani) | 1,819,008 | CLEARED | yes |
| M31 Something Worse | re-render 2026-11-26 (bell_B toll -6.6 dB under lead) | V1–V8 + V5_bell_B | 1,975,104 | CLEARED | yes |
| M20 Below | rev 2 | V1, V3, V4, V6 drone, V7 sub | 2,304,000 | **PLACEHOLDER**: composition cleared, >250 Hz brightness fix pending (SL, bible b33bf932) | **no** |
| M40 Victory | rev 1 (SL cleared, bible fc244dc6) | V1–V8 + V1–V8 `_cut` (PostReveal state, flag PLACEHOLDER, unused in M1); MistTile drops V2 (flag only) | 194,157, one-shot, no loop, no lead-in | CLEARED | yes |
| M41 Fallen | rev 1 (SL cleared, bible fc244dc6) | V1, V3 | 812,325, one-shot, no loop, no lead-in | CLEARED | yes |
| tuning_bell.wav (SFX) | — | WAV only | 153,696 | CLEARED | yes |
| amb_wind_gone.wav (SFX) | — | 1 s silence | 48,000 | PLACEHOLDER (not started) | no |

Not yet imported: M20 rev 2b (PLACEHOLDER re-import after the first playable; never `M20/rev1/` or `M20/rev2/`),
M43 (M20 hard-cuts into it; trigger is data: music_transitions.csv + music_state_flags.csv, placement pending SL).

Jingles: `data/audio/jingles.csv` maps BATTLE_WIN -> M40, GAME_OVER -> M41 (first playable: win/lose play them,
then return to the field when the jingle ends; PLACEHOLDER pacing, no skip rule).
