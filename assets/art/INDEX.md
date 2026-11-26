# Art index (Pixel Art Lead handoff rows, rev 2; Code Lead merges into hollowing/assets/art/INDEX.md)

| Asset (path under assets/art/) | Bible line | Size | Palette | Status |
|---|---|---|---|---|
| tiles/tamar/tamar_town.png (+ tamar_town.metatiles.json) — ground layer, opaque | Ch 1 L278–285, Tamar by day ("oasis town around one stone well"), Kesh row L36; Pass 11 §3 tiles/palettes | 128×72 sheet, 131 8×8 tiles, 43 16×16 metatiles | palettes/kesh/tamar_town (15 + transparent) | REVIEW |
| tiles/tamar/tamar_town_mist.png — ground, Mist redraw | Pass 11 §3 Mist rules (same-layout redraw, SL 2026-11-26) | 128×72, same layout | palettes/shared/mist_gray_ramp (8 + transparent; values PROPOSAL) | REVIEW |
| tiles/tamar/tamar_town_objects.png (+ tamar_town_objects.metatiles.json) — object layer, index 0 colour key | Pass 11 §3 (index-0 keying on layers above ground, SL 2026-11-26); stall L1232–1250; well | 128×40 sheet, 65 tiles (tile 0 empty), 18 metatiles (palm/stall/well 2×2, step, rock, tuft, jars, crate, reeds) | palettes/kesh/tamar_town (shared with ground) | REVIEW |
| tiles/tamar/tamar_town_objects_mist.png — objects, Mist redraw | Pass 11 §3 | 128×40, same layout | palettes/shared/mist_gray_ramp | REVIEW |
| sprites/field/edric.png (+ edric.anim.json) — rev 3: warrior build/stance, C3 gear (iron sword, leather, hood up) | Pass 11 §3 (16×24); Cast L137; C3 L4030; SL rev 2 QA note 3 (hood edge at ×1); Brad 2026-11-26 (warrior lad, classical depiction); SL facings ruling | 144×24 strip, 9 frames of 16×24 (down/up/left × step,stand,step; right = flip) | palettes/sprites/edric_field (15 + transparent) | REVIEW |
| sprites/battle/bell_warden.png (+ bell_warden.anim.json) — v2 | L288; Pass 8 L3213; Pass 12 L4148; SL 64×64 ruling; SL revision notes 2026-11-26 | 64×64, 1 frame (idle_0) | palettes/sprites/bell_warden (15 + transparent; slot 15 reserved for the TOLL glow) | REVIEW |

## Code Lead import log
- 2026-11-26 01:59 PST: rev 2 imported (Brad OK 01:55, SL style QA pass): tiles/tamar (4 PNG + 2 metatiles.json),
  sprites/battle/bell_warden.*, palettes kesh/tamar_town, shared/mist_gray_ramp, sprites/bell_warden. Hash-locked in
  `assets/art/import_manifest.md5` (CI step art_hash_lock). Not imported: removed palettes/kesh/{edric_field,bell_warden}.
  Import: nearest filter (project default), no mipmaps, lossless.
- Field Edric: rev 3 imported as PLACEHOLDER (SL conditional pass, bible c48dcdd9); rev 3b coming with the same names.
  Not hash-locked.
