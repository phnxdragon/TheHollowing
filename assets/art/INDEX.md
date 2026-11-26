# Art index (Pixel Art Lead handoff rows, production rev 3 / 3b, SL QA pass bible 33aab488; merged by the Code Lead)

| Asset (path under assets/art/) | Bible line | Size | Palette | Status |
|---|---|---|---|---|
| tiles/tamar/tamar_town.png (+ tamar_town.metatiles.json) — ground layer, opaque; rev 3 appends heat shimmer (rev 2 tile/metatile indices unchanged) | Ch 1 L278–285, Kesh row L36; Pass 11 §3; M1-05 list (heat shimmer) | 128×80 sheet, 147 8×8 tiles, 47 metatiles (+ sand_shimmer_0..3, `animations` block: 4 × 10 ticks, loop; ticks PROPOSAL) | palettes/kesh/tamar_town (15 + transparent) | CLEARED |
| tiles/tamar/tamar_town_mist.png — ground, Mist redraw | Pass 11 §3 Mist rules | 128×80, same layout | palettes/shared/mist_gray_ramp (8 + transparent; values PROPOSAL) | CLEARED |
| tiles/tamar/tamar_town_objects.png (+ tamar_town_objects.metatiles.json) — object layer, index 0 colour key; rev 3 appends stall_empty (dusk) 2×2 | Pass 11 §3; stall L1232–1250; A-01 L4308 ("at dusk it's gone with the stall") | 128×40 sheet, 76 tiles (tile 0 empty), 22 metatiles | palettes/kesh/tamar_town | CLEARED |
| tiles/tamar/tamar_town_objects_mist.png — objects, Mist redraw | Pass 11 §3 | 128×40, same layout | palettes/shared/mist_gray_ramp | CLEARED |
| sprites/field/edric.png (+ edric.anim.json) — **rev 3b**: hood set back (hair + lit young face), brass hilt at hip front/back, left step B legs separated; C3 gear | Pass 11 §3 (16×24); C3 L4030; SL rev 3 QA (bible c48dcdd9); Brad 2026-11-26 | 144×24 strip, 9 frames, same names/layout as rev 2/3 | palettes/sprites/edric_field (15 + transparent; slot 'w' iron highlight → 'c' skin light, unused before) | CLEARED |
| sprites/battle/edric.png (+ edric.anim.json) — new, hood down / lit face, iron sword drawn, faces left | Pass 11 §3 (battle party 24×32); C3 | 48×32 strip, 2 frames (idle_0, idle_1; 30 ticks each). Other states not drawn | palettes/sprites/edric_field (shared with field) | HELD (head fix; not imported) |
| sprites/battle/bell_warden.png (+ bell_warden.anim.json) — v3: thicker legs/arms; locked animation minimum | L288; Pass 8 §1 L3085; Pass 12 L4148; SL note (1) L4342 | 512×64 strip, 8 frames: idle_0–3 (8 ticks), tell_0–1 (6), attack (16), hit (12); non-idle ticks PROPOSAL | palettes/sprites/bell_warden (unchanged; slot 15 'G' used only in tell_1) | CLEARED |
| backdrops/well_cistern/far.png — opaque | Pass 11 §3 (2-layer parallax); dungeon L427/L1299; SL note (2) L4342 (mid-value) | 256×224 | palettes/kesh/cistern (15 + transparent, PROPOSAL; min luma 67 vs Warden bronze 1 = 31) | CLEARED |
| backdrops/well_cistern/near.png — index-0 keyed cutout (pillars, lintel, chain) | Pass 11 §3 | 256×224 | palettes/kesh/cistern | CLEARED |

Kesh tile-palette count: tamar_town 15 + cistern 15 = 30 / 48 (sprite palettes and the Mist ramp excluded per SL ruling).

## Code Lead import log
- 2026-11-26 01:59 PST: rev 2 imported (Brad OK 01:55, SL style QA pass): tiles/tamar (4 PNG + 2 metatiles.json),
  sprites/battle/bell_warden.*, palettes kesh/tamar_town, shared/mist_gray_ramp, sprites/bell_warden. Hash-locked in
  `assets/art/import_manifest.md5` (CI step art_hash_lock). Not imported: removed palettes/kesh/{edric_field,bell_warden}.
  Import: nearest filter (project default), no mipmaps, lossless.
- Field Edric: rev 3 imported as PLACEHOLDER (SL conditional pass, bible c48dcdd9); rev 3b coming with the same names.
  Not hash-locked.
- 2026-11-26 02:10 PST: rev 3/3b imported after SL QA (bible 33aab488): field Edric 3b (+ edric_field palette),
  Warden v3 8-frame strip (idle x4, tell x2, attack, hit; tell/attack/hit ticks 6/16/12 PLACEHOLDER until the battle
  feel pass), Tamar sheets/mist/JSONs with sand_shimmer_0..3 appended (no rev 2 index moved), bell_warden.gpl.
  New: backdrops/well_cistern/{far,near}.png + palettes/kesh/cistern (B1/B2 random battles ONLY, never the Warden).
  `stall_empty` is cut (SL) and is not in this drop's objects sheet (18 metatiles); the dusk map leaves the stall out.
  HELD: sprites/battle/edric.* (head-size fix pending): the party slot stays a 24x32 gray box anchored by the R3 frame
  corner (208, y). Warden backdrop (Tamar well at dusk) not drawn yet: flat mid-value gray-box placeholder.
- Hash record: the md5 block below is the record of what is imported. CI (art_hash_lock) checks the files against
  THIS block, so a cleared rev change updates the block in the same commit and does not fail CI.
  `assets/art/import_manifest.md5` is retired.

## Import hashes (md5, paths from the repo root)
```md5
04035b8ce971c860b1b9886ba9d0701e  assets/art/backdrops/well_cistern/far.png
9791d55b2bb9ac2239678a41a161c5fc  assets/art/backdrops/well_cistern/near.png
4beb9789afe6b821adc577d83da1e8a8  assets/art/palettes/kesh/cistern.gpl
083f1f0a9cb4dc5ae7110c0f93f86d1a  assets/art/palettes/kesh/cistern.hex
5c7b5f860a6fc13a01baed83ebd2bc4e  assets/art/palettes/kesh/tamar_town.gpl
acb61b794010f54b3555fb5d10da932b  assets/art/palettes/kesh/tamar_town.hex
3c918d49f3b77db677c185f62797901c  assets/art/palettes/shared/mist_gray_ramp.gpl
1345b522367ce5dd6bbfe16b31dc925b  assets/art/palettes/shared/mist_gray_ramp.hex
1b1b63b48e73329d9e68290549542d97  assets/art/palettes/sprites/bell_warden.gpl
e1b3257a49d31b0d470ee9f81288d973  assets/art/palettes/sprites/bell_warden.hex
be1b98ada753a3b82fddf760a1a72aef  assets/art/palettes/sprites/edric_field.gpl
367f1926a28fbeec2a94d1c3e920809d  assets/art/palettes/sprites/edric_field.hex
aa8b56d7654f413383605b49fd42c0fa  assets/art/sprites/battle/bell_warden.anim.json
e46d885baba98e12718072c5ec4c6f2a  assets/art/sprites/battle/bell_warden.png
5a1e01e4048ace6cb211d1e3737a34da  assets/art/sprites/field/edric.anim.json
2203393fb0618deb8867d3c28efaea51  assets/art/sprites/field/edric.png
020d727cd9c5a7d860411fecb5b3a0a3  assets/art/tiles/tamar/tamar_town.metatiles.json
99cbfa60138f6bf351a39ccca806f45d  assets/art/tiles/tamar/tamar_town.png
9ec2e343977f9f69c9fb8f0868b00837  assets/art/tiles/tamar/tamar_town_mist.png
e5d66833ebb1f8cbe522438a8ec670e5  assets/art/tiles/tamar/tamar_town_objects.metatiles.json
555c50996c832342af58c09a0d43d17a  assets/art/tiles/tamar/tamar_town_objects.png
edc6beb48318cae1a1df08d52a47b934  assets/art/tiles/tamar/tamar_town_objects_mist.png
```
