# Art index (Pixel Art Lead handoff rows, rev 3b + rev 4, SL QA bible a56ae244; merged by the Code Lead)

| Asset (path under assets/art/) | Bible line | Size | Palette | Status |
|---|---|---|---|---|
| tiles/tamar/tamar_town.png (+ tamar_town.metatiles.json) — ground layer, opaque; rev 3 appends heat shimmer (rev 2 tile/metatile indices unchanged) | Ch 1 L278–285, Kesh row L36; Pass 11 §3; M1-05 list (heat shimmer) | 128×80 sheet, 147 8×8 tiles, 47 metatiles (+ sand_shimmer_0..3, `animations` block: 4 × 10 ticks, loop; ticks PROPOSAL) | palettes/kesh/tamar_town (15 + transparent) | CLEARED |
| tiles/tamar/tamar_town_mist.png — ground, Mist redraw | Pass 11 §3 Mist rules | 128×80, same layout | palettes/shared/mist_gray_ramp (8 + transparent; values PROPOSAL) | CLEARED |
| tiles/tamar/tamar_town_objects.png (+ tamar_town_objects.metatiles.json) — object layer, index 0 colour key; rev 3c: stall_empty CUT (SL: dusk map leaves the object off); identical to rev 2 | Pass 11 §3; stall L1232–1250; L1257 | 128×40 sheet, 65 tiles (tile 0 empty), 18 metatiles; no index moved | palettes/kesh/tamar_town | CLEARED |
| tiles/tamar/tamar_town_objects_mist.png — objects, Mist redraw | Pass 11 §3 | 128×40, same layout | palettes/shared/mist_gray_ramp | CLEARED |
| palettes/kesh/tamar_town_dusk.gpl/.hex — **Tamar dusk palette swap (ch1_dusk), SL QA PASS, M1 final pending a device look** (hex sha256 7b21484d9166c443ce40ae558db019c6c01a9d29a271ab4ea530fd04fe66d6af, md5 7e1473f1682db0d6059a4269766b97a7; gpl sha256 77bab5cacc35e6903b99554c444e40963ed4f00e86b80a9329860afa2f3ad40b, md5 76bb2271109795a35267d1481c207838). Straight swap of the same tiles/tamar/tamar_town.png and tamar_town_objects.png at dusk map load, same 16 indices, no new tiles, no tint or shader, sprite palettes unchanged. Rose version: one new Kesh color, dusty rose (160,112,120) in the wall/sand-light slot (index 8). Kesh 43/48. Mauve zero-new alt rejected (SL 01:40). Device check owed by Brad on wall/floor contrast at x3 and x4. | SL 00:16 L4490; SL QA 01:40 / 02:06 (bible eaca6645); Tamar M1 block | palette only (16 entries) | palettes/kesh/tamar_town_dusk | CLEARED (M1 final, pending device look) |
| tiles/caravan/caravan_road.png (+ caravan_road.metatiles.json) — M1-32 caravan road / wagon camp ground, noon. Sand matches Tamar's ramp (same tamar_town palette, 0 new Kesh colours). East-west road ruts on rows 6–9; dune edges on every border except the east (exit to Tamar by day). No mist sheet (noon). | Pass 11 §3; SL 2026-11-26 10:06 PT (L4391); SL art QA 10:34 PT PASS (bible md5 2c3748c7) | 128×48 sheet, 96 8×8 tiles, 24 metatiles | palettes/kesh/tamar_town (shared, 15 + transparent) | CLEARED |
| tiles/caravan/caravan_road_objects.png (+ caravan_road_objects.metatiles.json) — M1-32 objects, index 0 colour key. One 2×2 wagon graphic (3/4 from the south) used for all six wagons; bottom row on y 5, top on y 4, at x 6, 12, 18, 24, 30 and the grain wagon at x 38. Scrub-and-rock set; rock_a at [37,5] closes the shoulder bypass. No cookfire. | same | 128×24 sheet, 33 tiles (tile 0 empty), 8 metatiles (wagon_tl/tr/bl/br, scrub_a/b, rock_a/b) | palettes/kesh/tamar_town (shared) | CLEARED |
| tiles/night_road/night_road.png (+ night_road.metatiles.json) — M1-35 night road ground, **rev b, SL QA PASS**. Palette swap of the caravan_road 24 ground metatiles (same indices); no moonlit crests. 48×14 map, road on y 6–9, dunes on the N/S edges and the west end. | Pass 7 §7 loc 8; SL QA 13:45 PT PASS (bible cc229697); current bible 8dd1a6aa | 128×48 sheet, 96 8×8 tiles, 24 metatiles | palettes/kesh/night_road (13 + transparent; dim amber index 10 shrine niche only) | CLEARED (rev b) |
| tiles/night_road/night_road_objects.png (+ night_road_objects.metatiles.json) — M1-35 objects, index 0 colour key, **rev b, SL QA PASS**. Wagon IDs kept for parity and are not placed. Adds scrub_c, rock_c, stones, and the 2×2 shrine (shrine_tl/tr/bl/br) at map [42,5]–[43,6]; front face is shrine_bl/_br. Dim amber only on shrine niche tiles 48 and 50. | same | 128×32 sheet | palettes/kesh/night_road (shared) | CLEARED (rev b) |
| tiles/mist/mist_patch.png (+ mist_patch.metatiles.json) — shared Mist tile patch for M1-35 (night_road) and M1-12, **rev b, SL QA PASS**. Fill, road-track, side/corner edges. On night_road every index is shown through palettes/shared/mist_gray_ramp_dim (two steps darker). | Pass 11 §3; SL QA 13:45 PT PASS (bible cc229697); current bible 8dd1a6aa | mist patch sheet | palettes/shared/mist_gray_ramp (day) / mist_gray_ramp_dim (night) | CLEARED (rev b) |
| tiles/mist/mist_fog.png (+ mist_fog.json) — 32×32 tileable fog overlay at 50% alpha, 1 px east every 16 frames, over full Mist cells only. Night uses the dim ramp. | Pass 11 §3; SL 13:45 (bible 8dd1a6aa) | 32×32 | palettes/shared/mist_gray_ramp / mist_gray_ramp_dim | CLEARED (rev b) |
| palettes/kesh/night_road.gpl/.hex — night road / shrine Kesh palette, **rev b, SL QA PASS** (hex sha256 f043d58d9c2a5fb3334b35c49f095167883078e1bca2e6e740a9459a5fcf196a, md5 91d2926377d90dfd95a049c071233975; gpl sha256 86a2d638ae89cd71f9f2238ce3b67e3f6d9dae13400d8b687949133ca00b3fae, md5 800c5c89754247426e717d0e506bb135). 13 colours + transparent. Dim amber (index 10) on the shrine niche only. Kesh 43/48 with tamar_town_dusk rose. | SL QA 13:45 PT PASS (bible cc229697); current bible 8dd1a6aa | palette only | palettes/kesh/night_road | CLEARED (rev b) |
| palettes/shared/mist_gray_ramp_dim.gpl/.hex — night-dim Mist ramp (same indices as mist_gray_ramp, two steps darker). (hex sha256 013d4e7fe2c6665a1bce9057f40c45504cb7868b6d69f64b495fb5fdaec43196, md5 04cc59f95842cb16e8f11f8a2c8be577; gpl sha256 8f8d28ef4b98056f44cf3656a82f62bd85b74a8f62b8b71df12eb49ce089ca2e, md5 41084e561a32ec8ff4db0044e4a7d7c3). Sprite palettes and the Mist ramp are excluded from the Kesh cap. | same | palette only | palettes/shared/mist_gray_ramp_dim | CLEARED (rev b) |
| sprites/field/edric.png (+ edric.anim.json) — **rev 3b**: hood set back (hair + lit young face), brass hilt at hip front/back, left step B legs separated; C3 gear | Pass 11 §3 (16×24); C3 L4030; SL rev 3 QA (bible c48dcdd9); Brad 2026-11-26 | 144×24 strip, 9 frames, same names/layout as rev 2/3 | palettes/sprites/edric_field (15 + transparent; slot 'w' iron highlight → 'c' skin light, unused before) | CLEARED |
| sprites/field/townsman.png (+ townsman.anim.json) — 16×24 civilian, 9-frame strip, 3 palette swaps (stall_keeper default, camel_trader, old man in gray and indigo, approved); pivot (8,23); 2-frame walk at 16 ticks (PLACEHOLDER, data) | Pass 11 §3 (16×24); SL Townsman QA PASS, bible a44fb334 / L4364 (c) | 144×24 strip, 9 frames, same layout as field Edric | palettes/sprites/townsman_stall_keeper (default) + townsman_camel_trader, townsman_old_man (15 + transparent) | CLEARED |
| sprites/field/townswoman.png (+ townswoman.anim.json) — 16×24 washerwoman, 9-frame strip, **no swaps**; pivot (8,23); 2-frame walk at 16 ticks (PLACEHOLDER, data). **Rev b** (not rev a): mid-dark clay dress reads against Tamar sand at ×1; apron cream; dark skirt outline. | Pass 11 §3 (16×24); SL Townswoman rev b PASS, bible f6e8b7ee / L4367 | 144×24 strip, 9 frames, same layout as field Edric | palettes/sprites/townswoman (15 + transparent) | CLEARED |
| sprites/field/child.png (+ child.anim.json) — 16×24, 9-frame strip; 20 px visible (4 empty rows at top, 8-row head); pivot (8,23); 2-frame walk at 16 ticks (PLACEHOLDER, data); 2 palettes: **child_girl default** (Mira, the well girl, dusty rose) and child_child (dusty teal); same silhouette, no gendered accessory. | Pass 11 §3 (16×24); SL Child PASS, bible f6e8b7ee / L4367 | 144×24 strip, 9 frames, same layout as field Edric | palettes/sprites/child_girl (default, same as child.hex) + child_child (15 + transparent) | CLEARED |
| sprites/field/tobin.png (+ tobin.anim.json) — 16×24 guildmaster, 9-frame strip, **no swaps**, stand-only for Ch 1 (walk slots are copies of the stand of that facing); pivot (8,23); deep olive coat, gold Tally sash, ledger at the hip; no hood. Off the Tamar day street. No portrait in this file. | Pass 11 §3 (16×24); SL Tobin field base PASS as proposed, bible 21155e9b / L4373 | 144×24 strip, 9 frames, same layout as field Edric | palettes/sprites/tobin (15 + transparent) | CLEARED |
| sprites/field/precentor.png (+ precentor.anim.json) — 16×24 shared Precentor base, 9-frame strip, **no swaps**, stand-only for M1 (walk slots are copies of the stand; walk due before Ch 5); pivot (8,23). **Rev b** (not rev a): 4-row belt bell reads at 1×, dark hard-edged cowl, face in cowl shadow with two pale 1 px eye points. Stationed at the Tamar well [11,9]. | Pass 11 §3 (16×24); SL Precentor rev b PASS, bible 5f596d65 / L4374 | 144×24 strip, 9 frames, same layout as field Edric | palettes/sprites/precentor (15 + transparent) | CLEARED |
| sprites/field/orrin.png (+ orrin.anim.json) — 16×24 Malk Orrin field sprite, 9-frame strip, **stand only** (walk slots copy each facing's stand); pivot (8,23); right = runtime h-flip of left (Pass 11). **SL QA PASS, M1 final** (2026-12-01 00:15 PT). Cowl pushed back, bare face, iron-gray robe one step lighter than the Precentor, bone stole straps and a bronze clasp (no belt-bell). Palette orrin_field reuses portrait rev b colors (0 new colors). Appears at TAMAR_DEV [12,9] facing left after the Warden (bible 9c8512f8). sha256 14f79735e02c03b7a3aded17d621a7473d9e9d7e0f297cf4a51bedbb90388aad. | Pass 11 §3 (16×24); SL QA 2026-12-01 00:15 PT, bible 9c8512f8 | 144×24 strip, 9 frames, same layout as the Precentor | palettes/sprites/orrin_field (15 + transparent, same hex as orrin_portrait) | CLEARED (M1 final) |
| sprites/field/tally.png (+ tally.anim.json) — 16×24 Tally base, 9-frame strip, **two palettes**: tally_hand (default) and tally_guard (swap); 2-frame walk at 16 ticks (PLACEHOLDER, as authored). Gold sash mid locked at (152,120,40); no olive. Tamar day street uses the tally sheet + tally_guard palette at the well approach [10,10] (moved from [13,6], which was not at the well). tally_hand stays authored for the wagon road crew; no wagon map exists yet, so the hand is not placed. | Pass 11 §3 (16×24); SL Tally base PASS, bible 5f596d65 / L4374 | 144×24 strip, 9 frames (2-frame walk @ 16 ticks PLACEHOLDER) | palettes/sprites/tally (= tally_hand, 15 + transparent); palettes/sprites/tally_guard (swap) | CLEARED |
| sprites/field/pilgrim.png (+ pilgrim.anim.json) — 16×24 Pilgrim base, 9-frame strip, **one gray palette, no swaps**. Look approved 10:10 PT (mid-gray robe, hood down, taupe cord, satchel; no stole, bell, sash or olive). **Rev a stand-in** (handoff art-src/pilgrim_rev_a/); rev b (ankle hem, hides boots) will replace the PNG later with no data change. Walk frames are kept in the sheet (2-frame @ 16 ticks PLACEHOLDER); on the caravan road map the pilgrims stand. Not on the Tamar day street. | Pass 11 §3 (16×24); SL Pilgrim look PASS, bible 16b5643f / L4392 | 144×24 strip, 9 frames (2-frame walk @ 16 ticks PLACEHOLDER) | palettes/sprites/pilgrim (15 + transparent); no swaps | CLEARED (rev a stand-in) |

| portraits/edric.png — Edric Thane portrait, **rev d, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 0fbdd277…, md5 0f553a2f). Replaces the gray 40×48 field-box placeholder. Shared palette with the field/battle sheets. | Pass 11 §3 / §4; C3; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/edric_field (shared, 15 + transparent) | CLEARED (rev d, M1 final) |
| portraits/tobin.png — Tobin Hask portrait, **rev d, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 da8266d9…, md5 7a00963b). Gold Tally sash. Shared palette with the field sheet. | Pass 11 §3 / §4; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/tobin (shared, 15 + transparent) | CLEARED (rev d, M1 final) |
| portraits/nell.png — Nell Ashby portrait, **rev a, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 813896e4…, md5 d7be18e1). | Pass 11 §3 / §4; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/nell_portrait (15 + transparent) | CLEARED (rev a, M1 final) |
| portraits/orrin.png — Precentor Malk Orrin portrait, **rev b, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 2f8300c6…, md5 c04f72b1). Pale scar; iron-gray robe. | Pass 11 §3 / §4; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/orrin_portrait (15 + transparent) | CLEARED (rev b, M1 final) |
| portraits/sefa.png — Sefa Ruun portrait, **rev b, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 afb92b8f…, md5 5c35d609). Tally gold sash is the accent; red wrap is a 1 px collar trim. | Pass 11 §3 / §4; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/sefa_portrait (15 + transparent) | CLEARED (rev b, M1 final) |
| portraits/ottilie.png — Ottilie Grane portrait, **rev b, M1 final**. SL QA PASS 2026-11-26 11:14 PT (bible md5 0ab19391; sha256 d992fda5…, md5 05fdbb99). Close Frostmere coif; level gaze. | Pass 11 §3 / §4; M1-06; SL QA 11:14 PT (hint L4408) | 40×48, index-0 cutout | palettes/sprites/ottilie_portrait (15 + transparent) | CLEARED (rev b, M1 final) |
| sprites/battle/edric.png (+ edric.anim.json) — rev 3c: adult proportions (head 8 px of 31, ~1/4), hood down, lit face, C3 gear; faces left | Pass 11 §3 (battle party 24×32); C3; SL QA 2026-11-26 (head fix) | 240×32 strip, 10 frames: idle_0–1 (unchanged slots), attack_0–1, cast_0–1, hit, ko, victory_0–1; non-idle ticks PROPOSAL; `pivot_frame_local: true`, pivot (12,31) → screen (220, y+31) at R3 | palettes/sprites/edric_field (shared) | CLEARED |
| sprites/battle/bell_warden.png (+ bell_warden.anim.json) — v3: thicker legs/arms; locked animation minimum | L288; Pass 8 §1 L3085; Pass 12 L4148; SL note (1) L4342 | 512×64 strip, 8 frames: idle_0–3 (8 ticks), tell_0–1 (6), attack (16), hit (12); non-idle ticks PROPOSAL | palettes/sprites/bell_warden (unchanged; slot 15 'G' used only in tell_1) | CLEARED |
| backdrops/well_cistern/far.png — opaque; rev 3c re-layout: short back wall y 0–37, floor from y 38 so every sprite row (y 14–160) stands on floor; vents moved into the arch passages (y 21–25), no orange on the floor | Pass 11 §3; dungeon L427/L1299; SL notes L4342 + QA 2026-11-26 | 256×224 | palettes/kesh/cistern (unchanged; min luma 67) | CLEARED (rev 4) |
| backdrops/well_cistern/near.png — index-0 keyed cutout (pillars, thin lintel, short chain) | Pass 11 §3 | 256×224 | palettes/kesh/cistern | CLEARED (rev 4) |
| backdrops/tamar_well_dusk/far.png — NEW, opaque: dusk sky bands, adobe row with lamplit windows, palms, the well with the Tuning Bell on its frame, mauve sand plaza | L711 Scene A; L4169 (Warden fought at the well); SL QA 2026-11-26 | 256×224 | palettes/kesh/tamar_well_dusk (11 reused from tamar_town + 4 new; min luma 65 vs Warden bronze 1 = 31) | CLEARED (rev 4c far.png; near + palette rev 4) |
| backdrops/tamar_well_dusk/near.png — NEW, index-0 cutout (palm left, adobe corner right) | Pass 11 §3 | 256×224 | palettes/kesh/tamar_well_dusk | CLEARED (rev 4c far.png; near + palette rev 4) |
| backdrops/caravan_road/far.png — M1-32 fight-1 / ROAD_TUTORIAL backdrop, **rev c, M1 final**. Far layer (opaque). Rev b layout passed 10:34 PT; rev c (10:41 PT) replaces the random sky speckle with banded Bayer dither. Pale noon sky and a flat dune line. 2-layer parallax. No Mist. Shares palettes/kesh/tamar_town (0 new Kesh colours). | Pass 11 §3; SL 10:18 / 10:34 / 10:41 PT (bible md5 30b44957) | 256×224 | palettes/kesh/tamar_town (shared, 15 + transparent) | CLEARED (rev c, M1 final) |
| backdrops/caravan_road/near.png — near layer, index-0 keyed cutout, **rev c, M1 final**. Packed noon road with one wagon wheel and sacks in the clear strip x 160–203. Rev c cuts the ground speckle by about half, especially in the enemy area, so a sand-toned DUNERAT still reads. Layers, size, palette and prop placement are unchanged from the rev b layout pass. Enemy area has 0 prop pixels. | Pass 11 §3; SL QA 2026-11-26 10:41 PT (bible md5 30b44957) | 256×224 | palettes/kesh/tamar_town (shared) | CLEARED (rev c, M1 final) |

Kesh tile-palette count (unique colours): **43 / 48** after tamar_town_dusk (night_road rev b 42 + 1 new dusty rose 160,112,120). 5 left. Sprite palettes and the Mist ramp are excluded per SL ruling. The M1-32 caravan road tiles and the caravan_road battle backdrop both reuse palettes/kesh/tamar_town, so they add 0 new region colours.

Both backdrop layers are assumed to draw behind all sprites (SNES BG order); the near layer never covers party, companion or enemy sprites.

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
- 2026-11-26 02:20 PST: rev 4 imported after SL QA (bible a56ae244): sprites/battle/edric.* (10-frame 240x32 strip:
  idle 0-1, attack x2, cast x2, hit, ko kneel, victory x2; non-idle ticks PLACEHOLDER), drawn at the R3 frame corner
  (208, y) == pivot (12,31) at (220, y+31). backdrops/well_cistern/{far,near} re-imported (new floor; B1/B2 only).
  backdrops/tamar_well_dusk/{far,near} + palettes/kesh/tamar_well_dusk: Warden backdrop as PLACEHOLDER (4b coming),
  NOT hash-locked (listed in the md5-placeholder block). Both backdrop layers draw behind every sprite and the UI
  (BattleView backdrop nodes at z -2/-1). Objects sheet/JSON unchanged (stall_empty cut, no index moved).
- Hash record: the md5 block below is the record of what is imported. CI (art_hash_lock, tools/check_art_hashes.sh)
  checks every art file against THIS block, so a cleared rev change updates the block in the same commit and does
  not fail CI. Files in the md5-placeholder block are imported but not locked.

- 2026-11-26 02:25 PST: tamar_well_dusk rev 4c CLEARED and FINAL (SL, bible f236f088): far.png re-imported (near.png
  and palettes/kesh/tamar_well_dusk unchanged). PLACEHOLDER lifted; all four files now hash-locked.

- 2026-11-26 09:15 PST: Townsman imported after SL QA PASS (bible a44fb334, L4364 (c)): sprites/field/townsman.* plus palettes/sprites/townsman{,_stall_keeper,_camel_trader,_old_man}. Old-man indigo approved. Hash-locked. Townswoman is in SL review and is not imported; her Tamar day-street slot stays a PLACEHOLDER gray box, as do the child, girl and Tally guard until those sheets are cleared.

- 2026-11-26 09:30 PST: Townswoman rev b imported after SL QA PASS (bible f6e8b7ee, L4367): sprites/field/townswoman.* + palettes/sprites/townswoman (no swaps). Import is rev b (mid-dark clay dress); rev a in handoff art-src/townswoman_rev_a/ was not imported. Hash-locked.

- 2026-11-26 09:31 PST: Child imported after SL QA PASS (bible f6e8b7ee, L4367): sprites/field/child.* + palettes/sprites/child{,_girl,_child}. child_girl (Mira, WELL_GIRL) is the default sheet; child_child is the swap. Hash-locked. Tally guard is still not delivered and stays a PLACEHOLDER gray box on TAMAR_DEV.

- 2026-11-26 09:48 PST: Tobin field base imported after SL QA PASS as proposed (bible 21155e9b, L4373): sprites/field/tobin.* + palettes/sprites/tobin (no swaps). Stand-only for Ch 1. Gold sash is the Tally guild mark; olive is Tobin's alone. Hash-locked. Not placed on TAMAR_DEV (day street stays at 8 palettes). The Precentor is still not imported (3 look fixes pending).

- 2026-11-26 10:00 PST: Precentor rev b imported after SL QA PASS (bible 5f596d65, L4374): sprites/field/precentor.* + palettes/sprites/precentor (no swaps). Import is rev b (4-row belt bell, hard-edged cowl, two eye points in shadow); rev a in handoff art-src/precentor_rev_a/ was not imported. Hash-locked. Wired to the TAMAR_DEV well slot [11,9]. Stand-only for M1.

- 2026-11-26 10:00 PST: Tally base imported after SL QA PASS (bible 5f596d65, L4374): sprites/field/tally.* + palettes/sprites/tally (= tally_hand, default) and tally_guard (swap). 2-frame walk at 16 ticks (PLACEHOLDER, as authored). Hash-locked. Tamar day TALLY_GUARD slot wired to sprite tally + palette tally_guard, posted at the well approach [10,10] (moved from [13,6], which was not at the well; nearest open south-approach tile, directly south of the well and east of the warden trigger, so the scripted walk from the girl still reaches [9,10]). tally_hand is not on TAMAR_DEV (wagon maps do not exist yet). Day-street palette cap stays 8.

- 2026-11-26 10:10 PST: Pilgrim field base imported as a **rev a stand-in** after SL look PASS (bible 16b5643f, L4392): sprites/field/pilgrim.* + palettes/sprites/pilgrim (no swaps). PNG is art-src/pilgrim_rev_a/ (md5 5b77738434ad6b72613d26bb3c42f0cb), not the later handoff assets copy (7a149b5943a2fb6c474be11bb9380cad, likely the hem-fix wip). Hex is identical across both. Anim notes record the 10:10 PASS and the rev b hem fix; frame data is unchanged. Hash-locked by sprite id pilgrim so rev b is a PNG swap. Walk frames kept; not placed on TAMAR_DEV.

- 2026-11-26 10:34 PST: Caravan road tiles and objects imported after SL art QA PASS (bible 2c3748c7, 10:34 PT): tiles/caravan/caravan_road{,_objects}.{png,metatiles.json}. Reuses palettes/kesh/tamar_town (0 new Kesh colours). md5 caravan_road.png 104cbf5c5821397007d08ad1cc6303ec, caravan_road.metatiles.json 5c0d051533bdc624d22f34be9f249e0f, caravan_road_objects.png 565fb41207916e48686c8d73962c44ac, caravan_road_objects.metatiles.json 92d8c17b57e13e92be439f61ddeb5cb0. Replaces gray-box tiles on caravan_road; wagons are 2×2 (tops y 4, bottoms y 5); rock_a at [37,5] closes the shoulder bypass. Hash-locked.

- 2026-11-26 10:41 PST: Caravan road battle backdrop imported as **rev c, M1 final** after SL QA PASS (bible 30b44957, 10:41 PT): backdrops/caravan_road/{far,near}.png. Rev b was not committed (handoff assets had already moved to rev c; rev b remains in art-src/caravan_road_backdrop_rev_b/). far.md5 702a230b2bb370a07205baa01d7b6035 (sha256 1780b16d…), near.md5 23ec326d65230a0a9417fd68efd2da78 (sha256 4605bc79…). Same layers, size and tamar_town palette as rev b. Hooked via battle_backdrops.csv map id caravan_road (ROAD_TUTORIAL and all road formations). Hash-locked.

- 2026-11-26: Six Ch 1 party portraits imported after SL QA PASS (11:14 PT, bible md5 0ab19391): edric rev d (sha256 0fbdd277…), tobin rev d (da8266d9…), nell rev a (813896e4…), orrin rev b (2f8300c6…), sefa rev b (afb92b8f…), ottilie rev b (d992fda5…). Hash-locked with palettes/sprites/{nell,orrin,sefa,ottilie}_portrait; edric and tobin reuse edric_field and tobin. TextBoxView draws these 40×48 sheets in the portrait window; speakers with no sheet still get the gray 40×48 placeholder. Battle boxes stay portrait-free (L4368).

- 2026-11-30: QC-008 target cursor imported as **rev b, M1 final** (Pixel Art 12:10 PT, bible 8fbb0eb9): ui/target_cursor.png (sha256 e8c9d2b6…, verified in full) + target_cursor.json (sha256 a5b3f831…, verified in full), palette palettes/ui/target_cursor (locked UI base pair 16,16,48 / 248,248,248). One 8×8 TL corner tile, engine-flipped for TR/BL/BR; 2 frames (rest, out) toggling every 8 ticks. BattleView draws it 1 px outside the tap frame and replaces the QC-008 PLACEHOLDER outline. The json `status` text still reads "PROPOSAL pending SL QA"; the M1-final call is the Pixel Art/JP handoff. Hash-locked.


- 2026-12-01: Orrin field sprite imported after SL QA PASS as **M1 final** (bible 9c8512f8, 00:15 PT): sprites/field/orrin.png (sha256 14f79735e02c03b7a3aded17d621a7473d9e9d7e0f297cf4a51bedbb90388aad, md5 958a9a362e108171dde40ce1789c6b59) + orrin.anim.json (sha256 111e4a87069bbbf23d3e24511d42f0ebe560a556f4b35d22e7f1a5f95b3408e3, md5 3a0ef02de3dd170f605a9a18b090dbdd) + palettes/sprites/orrin_field (gpl sha256 8a99170484113eafc36c6f0504178e0215795f2f1739ca17f00abce72e2a0824, hex sha256 ef5c97a87736c4e4f114df46e03d99fd2267dad6e64201ad81d0880432fc3d0d). Stand frames down/up/left; right mirrored at runtime. No walk cycle in M1. Hash-locked.

- 2026-12-01: Rose tamar_town_dusk palette imported after SL QA PASS as **M1 final pending a device look** (bible eaca6645, 01:40 / 02:06): palettes/kesh/tamar_town_dusk.gpl (sha256 77bab5cacc35e6903b99554c444e40963ed4f00e86b80a9329860afa2f3ad40b, md5 76bb2271109795a35267d1481c207838) + tamar_town_dusk.hex (sha256 7b21484d9166c443ce40ae558db019c6c01a9d29a271ab4ea530fd04fe66d6af, md5 7e1473f1682db0d6059a4269766b97a7). Same tiles and indices as tamar_town, swapped at dusk map load. No tint or shader. Mauve alt not imported. Kesh 43/48. Hash-locked.
- 2026-12-01: M1-35 night_road / Mist / dim-ramp art imported as **rev b** after SL art QA PASS (bible cc229697, 13:45 PT; current bible 8dd1a6aa): tiles/night_road/night_road{,_objects}.{png,metatiles.json}, tiles/mist/mist_patch.{png,metatiles.json}, tiles/mist/mist_fog.{png,json}, palettes/kesh/night_road.{gpl,hex}, palettes/shared/mist_gray_ramp_dim.{gpl,hex}. Hashes match handoff/pixel-art/assets/art/INDEX.md. Mauve dusk alt and night_road rev a not imported. Kesh 43/48. Hash-locked.

## Import hashes (md5, paths from the repo root)
```md5
5d37f19d1408a6c51bda04ccee42e677  assets/art/backdrops/tamar_well_dusk/far.png
b6a718d8aef05a5385def4fdce80e495  assets/art/backdrops/tamar_well_dusk/near.png
021acb22d9a4369d95c669e854f0e543  assets/art/backdrops/well_cistern/far.png
d525aa021da566f1aefb9dbd15eb31bc  assets/art/backdrops/well_cistern/near.png
702a230b2bb370a07205baa01d7b6035  assets/art/backdrops/caravan_road/far.png
23ec326d65230a0a9417fd68efd2da78  assets/art/backdrops/caravan_road/near.png
4beb9789afe6b821adc577d83da1e8a8  assets/art/palettes/kesh/cistern.gpl
083f1f0a9cb4dc5ae7110c0f93f86d1a  assets/art/palettes/kesh/cistern.hex
5c7b5f860a6fc13a01baed83ebd2bc4e  assets/art/palettes/kesh/tamar_town.gpl
acb61b794010f54b3555fb5d10da932b  assets/art/palettes/kesh/tamar_town.hex
76bb2271109795a35267d1481c207838  assets/art/palettes/kesh/tamar_town_dusk.gpl
7e1473f1682db0d6059a4269766b97a7  assets/art/palettes/kesh/tamar_town_dusk.hex
800c5c89754247426e717d0e506bb135  assets/art/palettes/kesh/night_road.gpl
91d2926377d90dfd95a049c071233975  assets/art/palettes/kesh/night_road.hex
41084e561a32ec8ff4db0044e4a7d7c3  assets/art/palettes/shared/mist_gray_ramp_dim.gpl
04cc59f95842cb16e8f11f8a2c8be577  assets/art/palettes/shared/mist_gray_ramp_dim.hex
49e704358a5c705dffc90a194b11f19f  assets/art/palettes/kesh/tamar_well_dusk.gpl
15279164cdeb6234c0cf6aa8868202c0  assets/art/palettes/kesh/tamar_well_dusk.hex
3c918d49f3b77db677c185f62797901c  assets/art/palettes/shared/mist_gray_ramp.gpl
1345b522367ce5dd6bbfe16b31dc925b  assets/art/palettes/shared/mist_gray_ramp.hex
1b1b63b48e73329d9e68290549542d97  assets/art/palettes/sprites/bell_warden.gpl
e1b3257a49d31b0d470ee9f81288d973  assets/art/palettes/sprites/bell_warden.hex
be1b98ada753a3b82fddf760a1a72aef  assets/art/palettes/sprites/edric_field.gpl
367f1926a28fbeec2a94d1c3e920809d  assets/art/palettes/sprites/edric_field.hex
aa8b56d7654f413383605b49fd42c0fa  assets/art/sprites/battle/bell_warden.anim.json
e46d885baba98e12718072c5ec4c6f2a  assets/art/sprites/battle/bell_warden.png
3d916590b2e1171d35dc163f3a345cfd  assets/art/sprites/battle/edric.anim.json
38564f987f8f1fa15edf5fb7565986b7  assets/art/sprites/battle/edric.png
5a1e01e4048ace6cb211d1e3737a34da  assets/art/sprites/field/edric.anim.json
2203393fb0618deb8867d3c28efaea51  assets/art/sprites/field/edric.png
020d727cd9c5a7d860411fecb5b3a0a3  assets/art/tiles/tamar/tamar_town.metatiles.json
99cbfa60138f6bf351a39ccca806f45d  assets/art/tiles/tamar/tamar_town.png
9ec2e343977f9f69c9fb8f0868b00837  assets/art/tiles/tamar/tamar_town_mist.png
e5d66833ebb1f8cbe522438a8ec670e5  assets/art/tiles/tamar/tamar_town_objects.metatiles.json
555c50996c832342af58c09a0d43d17a  assets/art/tiles/tamar/tamar_town_objects.png
edc6beb48318cae1a1df08d52a47b934  assets/art/tiles/tamar/tamar_town_objects_mist.png
5c0d051533bdc624d22f34be9f249e0f  assets/art/tiles/caravan/caravan_road.metatiles.json
104cbf5c5821397007d08ad1cc6303ec  assets/art/tiles/caravan/caravan_road.png
92d8c17b57e13e92be439f61ddeb5cb0  assets/art/tiles/caravan/caravan_road_objects.metatiles.json
565fb41207916e48686c8d73962c44ac  assets/art/tiles/caravan/caravan_road_objects.png
b409be8b5dc8ac93de55be97f8ea6258  assets/art/tiles/mist/mist_patch.png
4624cd9058c2f0544f13d19593097053  assets/art/tiles/mist/mist_patch.metatiles.json
e239ae9251913b658c96553be7e09eea  assets/art/tiles/mist/mist_fog.png
9ba5d84a7e52db2e95d76e3e570df4cc  assets/art/tiles/mist/mist_fog.json
7c99721b9550d7578ea723d809d71f54  assets/art/tiles/night_road/night_road.png
c9a955ecd3bb53d142644e3ae0675b85  assets/art/tiles/night_road/night_road.metatiles.json
f3a41dce0cde243357eb15d00f7f2a02  assets/art/tiles/night_road/night_road_objects.png
f8f2abe15998028a0e891289231533a2  assets/art/tiles/night_road/night_road_objects.metatiles.json
4bb9d3ad27f9d16fb26588fe3b0b626f  assets/art/sprites/field/townsman.png
a59d614c7d46e5c87a2f174236ce9253  assets/art/sprites/field/townsman.anim.json
ba9511310d77c6838ef1ad4a48c7a846  assets/art/palettes/sprites/townsman.gpl
f48874ff767ef212add5743141123fb3  assets/art/palettes/sprites/townsman.hex
326cac4056a827295665873835ca84bd  assets/art/palettes/sprites/townsman_camel_trader.gpl
1e6a6d730b0e0198b25bbf5263f8e4f8  assets/art/palettes/sprites/townsman_camel_trader.hex
35847ee584539630345b52f1d68d3a56  assets/art/palettes/sprites/townsman_old_man.gpl
7b154ed4b91c2afa1a24510dddc42e9f  assets/art/palettes/sprites/townsman_old_man.hex
ba9511310d77c6838ef1ad4a48c7a846  assets/art/palettes/sprites/townsman_stall_keeper.gpl
f48874ff767ef212add5743141123fb3  assets/art/palettes/sprites/townsman_stall_keeper.hex
07676a8858075710c6f5c84c450f2077  assets/art/sprites/field/townswoman.png
e50b0b31b878056e4ac8f56ef9eb6e3c  assets/art/sprites/field/townswoman.anim.json
024d400342dbf452f769611cec400103  assets/art/palettes/sprites/townswoman.gpl
4aa374256ce929fdca89ef06555a38b5  assets/art/palettes/sprites/townswoman.hex
38b14476c2d56b8a784bd8eab6add386  assets/art/sprites/field/child.png
7e963d33a7a276eee11d8431e979a5fe  assets/art/sprites/field/child.anim.json
a723946c34c449cfb721642e6e608d5e  assets/art/palettes/sprites/child.gpl
58be5183ed846c21a156edd707ed0a43  assets/art/palettes/sprites/child.hex
3db40e75dbb7f88a279340ffcf6546a3  assets/art/palettes/sprites/child_child.gpl
454d464d219d8168c1ce2571abcde775  assets/art/palettes/sprites/child_child.hex
a723946c34c449cfb721642e6e608d5e  assets/art/palettes/sprites/child_girl.gpl
58be5183ed846c21a156edd707ed0a43  assets/art/palettes/sprites/child_girl.hex
2ac330fab5cb3258980baedcde1da5e2  assets/art/sprites/field/tobin.png
1b0492e584463713abcedd5cc09ff214  assets/art/sprites/field/tobin.anim.json
3234f527b6046e7fc10164f687f2b72e  assets/art/palettes/sprites/tobin.gpl
14dd4fb77e79b5f96f4fd0ac894e073a  assets/art/palettes/sprites/tobin.hex
f85fc0742d62293776235c5a2d4dce86  assets/art/sprites/field/precentor.png
fddf6e20e56c8e6f8779daa8f92f73b1  assets/art/sprites/field/precentor.anim.json
c5f5c20df7ea56dc906cfebe9093fd2d  assets/art/palettes/sprites/precentor.gpl
3e2e6126c304cf78cfeceffa1a34e52a  assets/art/palettes/sprites/precentor.hex
958a9a362e108171dde40ce1789c6b59  assets/art/sprites/field/orrin.png
3a0ef02de3dd170f605a9a18b090dbdd  assets/art/sprites/field/orrin.anim.json
c002dca4964a22f6af55111dd9f87d36  assets/art/palettes/sprites/orrin_field.gpl
68f2655f4ccae7dbed4cbe401a81df86  assets/art/palettes/sprites/orrin_field.hex
8c6cdc3fa68b1c004163b2291c54cefe  assets/art/sprites/field/tally.png
d8422f09ed7b6f41333c810fb05e8bc1  assets/art/sprites/field/tally.anim.json
03fdacd2f6d40fd9376ec37c4940fb5d  assets/art/palettes/sprites/tally.gpl
2fc13a8e454be138feb0d1a54ed7e56d  assets/art/palettes/sprites/tally.hex
9b19cd738268c484f8865695448296b7  assets/art/palettes/sprites/tally_guard.gpl
69b391d7d97e1751f271f62e6a7c5cd5  assets/art/palettes/sprites/tally_guard.hex
03fdacd2f6d40fd9376ec37c4940fb5d  assets/art/palettes/sprites/tally_hand.gpl
2fc13a8e454be138feb0d1a54ed7e56d  assets/art/palettes/sprites/tally_hand.hex
5b77738434ad6b72613d26bb3c42f0cb  assets/art/sprites/field/pilgrim.png
b323d598f1c40f8774c67e0b30a7c7ed  assets/art/sprites/field/pilgrim.anim.json
152de35a1da3e853ebd52c5bf29a1a2b  assets/art/palettes/sprites/pilgrim.gpl
a66f4d3a43b37c3be3826deb67960ccd  assets/art/palettes/sprites/pilgrim.hex
0f553a2f0c42ed8ddd66c93805133866  assets/art/portraits/edric.png
7a00963b4a66192985816a8b9b042082  assets/art/portraits/tobin.png
d7be18e16b2e4fe5b32605d0f44f2c2d  assets/art/portraits/nell.png
c04f72b167dea678bd38f68b25e228d4  assets/art/portraits/orrin.png
5c35d6094f990833d4fe2f137773410e  assets/art/portraits/sefa.png
05fdbb99640af3387bf982a78d585477  assets/art/portraits/ottilie.png
4d696909bcbad5d24f9dd327453acc0f  assets/art/palettes/sprites/nell_portrait.gpl
ea319346ee38ffe24b9fb61ca4ec52ea  assets/art/palettes/sprites/nell_portrait.hex
efdae1764ea42ecd8d4f13034cf3c420  assets/art/palettes/sprites/orrin_portrait.gpl
68f2655f4ccae7dbed4cbe401a81df86  assets/art/palettes/sprites/orrin_portrait.hex
0262b506acea46099ac03d065058ced8  assets/art/palettes/sprites/sefa_portrait.gpl
6396d0c96b8fdbba8728bc8937eb2782  assets/art/palettes/sprites/sefa_portrait.hex
f63ca6cbd0bbcc117ba565c5a3a6d1fa  assets/art/palettes/sprites/ottilie_portrait.gpl
53d3d4710b386461d8e41a618f00d1ef  assets/art/palettes/sprites/ottilie_portrait.hex
aa5dcffa6aa2fd1c3c810d7c24378d9a  assets/art/ui/target_cursor.png
851cf677eb8cfc40970cd255a59c966f  assets/art/ui/target_cursor.json
db963c604a566d6de985df0f2caa3967  assets/art/palettes/ui/target_cursor.gpl
95c675d93750916d2c6ed483ab397899  assets/art/palettes/ui/target_cursor.hex
```

## Imported, not hash-locked (PLACEHOLDER)
```md5-placeholder
```
