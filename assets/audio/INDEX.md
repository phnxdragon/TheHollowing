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
| M20 Below | rev 2b (handoff `M20/` root; `rev1/` and `rev2/` are A/B only, never imported) | V1, V3, V4, V6 drone, V7 sub | 2,304,000 | **PLACEHOLDER**: SL cleared rev 2b (bible L4347); handoff status REVIEW, hash-lock waits on the iPhone-speaker check | **no** |
| M40 Victory | rev 1 (SL cleared, bible fc244dc6) | V1–V8 + V1–V8 `_cut` (PostReveal state, flag PLACEHOLDER, unused in M1); MistTile drops V2 (flag only) | 194,157, one-shot, no loop, no lead-in | CLEARED | yes |
| M41 Fallen | rev 1 (SL cleared, bible fc244dc6) | V1, V3 | 812,325, one-shot, no loop, no lead-in | CLEARED | yes |
| M43 The Summoning | rev 2 (handoff `M43/` root only; never `M43/rev1/`; bible L4355) | V1–V8 (opening strike and the final single E4 toll live in V5; no bell SFX) | 2,286,984, one-shot, no loop, no lead-in | CLEARED (`start` + `tile_gray_sync` flags PLACEHOLDER) | yes |
| M01 Title / caravan road | rev 1 (bible L4359) | 8 stems, Default | 2,504,400 loop; entries title = 0, caravan_road = 260,875 (bar 3) | CLEARED | yes |
| M02 Naming | rev 1 (bible L4357, L4358) | V1_lead, V3_bass | 2,194,368 loop | CLEARED | yes |
| M07 The Shrine | rev 1 (bible L4360, L4361) | V1_lead, V3_bass, V4_breath | 3,072,000 loop; -4.0 dBFS mix peak is an intended per-cue exception | CLEARED | yes |
| tuning_bell.wav (SFX) | — | WAV only | 153,696 | CLEARED | yes |
| amb_wind_gone.ogg + .sfx.json (SFX bus, dry loop) | rev 1 (bible L4356) | — | 1,536,000 loop 0..1,536,000 | CLEARED; fade in/out 1.0 s and playback gain 0.0 dB in the .sfx.json are PLACEHOLDER (read at runtime, not hardcoded) | ogg yes (json no: it carries PLACEHOLDER numbers) |
| sfx_error.wav + .sfx.json (SFX bus, dry one-shot) | rev a (SL QA 11:12 PT, md5 529dcd88, bible hint L4407) | — | 3,840 samples at 48 kHz (80 ms), peak −6.0 dBFS | CLEARED (M1 final); loudness on the iPhone speaker still needs an on-device check | wav yes |
| sfx_buy.wav + .sfx.json (SFX bus, dry one-shot) | M1 final (SL QA 12:19 PT, md5 c8e624b4, bible 8fbb0eb9) | — | 2,880 samples at 48 kHz (60 ms), peak −6.0 dBFS | CLEARED (M1 final); loudness on the iPhone speaker still needs an on-device check | wav yes |

Cue placements (title, naming, road, shrine, save UI) are data: `data/audio/music_placements.csv`, read by
`MusicDirector`; Fight 1's return cue after M40 is `data/audio/battle_return_music.csv` (ROAD_TUTORIAL -> M10).

Jingles: `data/audio/jingles.csv` maps BATTLE_WIN -> M40, GAME_OVER -> M41 (first playable: win/lose play them,
then return to the field when the jingle ends; PLACEHOLDER pacing, no skip rule).
