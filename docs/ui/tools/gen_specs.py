#!/usr/bin/env python3
"""Write docs/ui/spec/battle.md and docs/ui/spec/devices.md from ui_model.py."""
import hashlib, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ui_model as M
UI = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")
BIBLE_PATH = "/workspace/jrpg/game-bible.md"

def bible_stamp():
    data = open(BIBLE_PATH, "rb").read()
    return hashlib.md5(data).hexdigest()[:8], data.count(b"\n")

BIBLE_MD5, BIBLE_LINES = bible_stamp()


def anchor(p, t):
    if t.kind == "secondary": return "game image (game px)"
    if t.kind == "advance": return "safe area (whole)"
    if t.id.startswith("a03_"):
        return f"safe.{'left' if p.hand == 'right' else 'right'} (opposite bar), top-aligned to row 1 (A-03, Pass 11 §6)"
    if p.fallback and t.id.startswith("foot_"):
        return f"safe.{'left' if p.hand == 'right' else 'right'} (R1: opposite bar), bottom-aligned to row 5"
    return f"safe.{p.hand}, centred on safe centre Y"


def table(p):
    S = p.device.s; sx, sy = p.safe[0], p.safe[1]
    out = ["| id | label | action on tap | rect pt (x, y, w×h) | safe-rel pt (x, y) | px (x, y, w×h) | game px | state | anchor |",
           "|---|---|---|---|---|---|---|---|---|"]
    for t in p.targets:
        r = t.px
        out.append(f"| `{t.id}` | {t.label} | {t.action} | {f(r[0]/S)}, {f(r[1]/S)}, {f(r[2]/S)}×{f(r[3]/S)} | "
                   f"{f((r[0]-sx)/S)}, {f((r[1]-sy)/S)} | {r[0]}, {r[1]}, {r[2]}×{r[3]} | "
                   f"{', '.join(map(str, t.game)) if t.game else '—'} | {t.state} | {anchor(p, t)} |")
    if not p.targets: out.append("| — | — | no touch UI | — | — | — | — | — | — |")
    return out


F1_TEXT = ("**Side-bar font (F1, LOCKED, decisions log; Pass 11 §6):** the side-bar font scale is independent of the image scale k and always a whole number: "
           "×5 on iPhone 15/16 (and 14), ×4 on 16 Pro, ×3 on iPhone 11, ×2 in the PC touch column. Binding Pixel Art conditions: "
           "(1) every scale is an integer multiple of the one ×1 font sheet (`menu8x8@1x`), sampled nearest-neighbour; (2) no separate hi-res redraw; "
           "(3) glyph edges land on whole device pixels (no fractional offsets) — the glyph origin is 8 pt in from the row edge and floored to a whole device px at @2x/@3x, so every edge is origin + i·8n px. "
           "Mixed pixel density beside the image is an accepted risk (SL). Checker: integer n, n = the device value, font source/filter, glyph origin whole px, glyph run inside the padded row.")



def lead_game_rects(game):
    """Lead-device (iPhone 15/16, ×4 @3x) derived px and pt for a game-px rect."""
    d = M.DEVICES["iphone15"]
    safe = M.safe_px(d)
    k = M.scale_for(safe)
    img = M.image_px(safe, k)
    r = M.g2px(img, k, game)
    S = d.s
    return f"{game[0]},{game[1]},{game[2]},{game[3]}", f"{r[0]}, {r[1]}, {r[2]}×{r[3]}", f"{f(r[0]/S)}, {f(r[1]/S)}, {f(r[2]/S)}×{f(r[3]/S)}"


def qc008_text():
    # Hashes verified from the Pixel Art handoff of rev b (files not yet in this repo at generation time).
    PNG = "e8c9d2b6279d14f8c204ecfe475e7b571c9a4f7fd71edd568c2178da15cce6b1"
    JSON = "a5b3f83193abd82c8c9c23c314d3e5b1a6468797c3cf2afd2c4e2af536d1fb48"
    examples = [
        ("ROAD_TUTORIAL DUNERAT A", M.tap_frame(M.ENEMY_SLOTS[0])),
        ("ROAD_TUTORIAL DUNERAT B", M.tap_frame(M.ENEMY_SLOTS[1])),
        ("WARDEN_FIGHT Warden (no padding, QC-002)", M.tap_frame(M.WARDEN)),
        ("party pad, {HERO} / Edric (R3)", M.PARTY_PAD(M.PARTY[0][1])),
    ]
    lines = [
        "**Target cursor (QC-008, M1 final, SL QA PASS 2026-11-26 12:10 PT, rev b; shape approved 12:04 PT; Pass 7 §7 Ch 1, Pass 11 §6):** "
        "four corner brackets from one 8×8 top-left corner tile, engine-flipped to the other three corners "
        "(TR flip-h, BL flip-v, BR flip-h+flip-v). Arms are **2 px thick** in locked UI navy (16,16,48) and **4 px long**, "
        "with a **1 px** locked UI white (248,248,248) outline on the outer edges only (M1-34 base pair, decisions log 12:06 PT; "
        "the 12:04 PT rev-a 1 px white arms failed on sand and Mist at ×3). No alpha, never hidden. "
        "Two frames: frame 2 is moved 1 px outward (tile top-left stays put; the pulse is drawn further out inside the tile), "
        "toggling every 8 ticks at 60 fps (16-frame cycle).",
        "  - **Placement:** brackets sit **1 px outside the full tap frame**. For small enemies the tap frame is the CSV slot padded 2 px each side "
        "(decisions log 12:10 PT: “the CSV slot plus 2 px, with the brackets 1 px outside that”). "
        "The Warden tap frame is the full 64×64, no padding (QC-002). The party-pad tap frame is 33×33 at (204,7) (R3). "
        "Enemy positions come from `data/battle/formation_slots.csv`.",
        "  - **Column highlight:** when the cursor is on a party sprite, the side-column party rows keep their row highlight.",
        "  - **Party-pad crowding (accepted, 12:10 PT):** on the 33×33 party pad the brackets crowd Edric but stay clear of his silhouette. No layout change.",
        "  - **Asset:** `assets/art/ui/target_cursor.png` (sha256 `" + PNG + "`), placement data `assets/art/ui/target_cursor.json` "
        "(sha256 `" + JSON + "`). Hashes verified from the Pixel Art handoff of rev b; Code Lead imports them into `assets/art/ui/`.",
        "  - **Worked examples** (game px; lead device iPhone 15/16 ×4 @3x derived px / pt). Corner tiles are 8×8 at the origins below (same for both frames):",
    ]
    for name, tap in examples:
        g, px, pt = lead_game_rects(tap)
        corners = M.cursor_corner_origins(tap)
        cstr = ", ".join(f"{k.upper()} ({v[0]},{v[1]})" for k, v in corners.items())
        lines.append(f"    - {name}: tap frame `{g}` → {px} px = {pt} pt. Tiles: {cstr}.")
    return "\n".join(lines)

def battle_md():
    L = []; a = L.append
    a("# Battle screen: touch spec (M1-07, iPhone 15/16 lead device)")
    a("")
    a("Status: sample **CLEARED by SL** (2026-11-26); batch 2 below applies the SL's M1-07 rulings and adds the sub-screens. "
      "Batch 3: SL rulings C1–C4 applied; items still marked PROPOSAL await SL/JP review. Generated by `docs/ui/tools/gen_specs.py`; checked by `docs/ui/tools/check_layout.py`.")
    a("")
    a(f"Bible md5 {BIBLE_MD5}, {BIBLE_LINES} lines. Refs by Pass and § (no line numbers; they move): Pass 11 §2 (display, safe area, scale), Pass 11 §3 (sprite sizes, battle layout), "
      "Pass 11 §4 (dialogue layout), Pass 11 §6 (input, touch rules, CC-01, M1-07 rulings), Pass 6 §1 (spells), Pass 9 §2–3 (bag, consumables), "
      "Pass 7 §7 Ch 1 (battle tutorial strings and ROAD_TUTORIAL slots), Pass 12 §2 (RUN%), Pass 12 §5 (Ch 1 enemies, Warden check); decisions log entries CC-01, CC-02, M1-07 rulings, QC-008 (12:04 PT and 12:10 PT).")
    a("")
    a("Sheets: `docs/ui/layouts/iphone15-landscape-battle.svg` (device sheet incl. R1 fallback), `docs/ui/screens/battle-spell.svg`, "
      "`battle-item.svg`, `battle-targeting.svg`, `battle-run-blocked.svg`, `battle-modal-box.svg` (each + `.png`).")
    a("")
    a("## Device and image (Pass 11 §2)")
    a("| Item | Value |")
    a("|---|---|")
    a("| Device | 2556×1179 px @3x = 852×393 pt |")
    a("| Insets (landscape, UIKit, iOS 17/18) | L 59 / R 59 / T 0 / B 21 pt. Source: useyourloaf.com \"iPhone 15 Screen Sizes\" (Simulator), safearea tables; bottom 21 pt per SL ruling R2 |")
    a("| Safe area | 734×372 pt = 2202×1116 px at (177, 0) px |")
    a("| Scale | ×4 = 1024×896 px (341.33×298.67 pt) at (766, 110) px; ×5 needs 1120 px > 1116 (misses by 4 px) |")
    a("| Side bars | 589 px = 196.33 pt each; column 188.33 pt wide (bar − 8 pt image-side gap), flush to the safe edge |")
    a("| Status bar | hidden in-game (R1). Display Zoom unsupported for M1 |")
    a("")
    a("Coordinates: pt from the screen's top-left in the current orientation; **safe-rel** = pt from the safe-area origin (what `data/ui` should store, see `layout-schema.md`). 1 game px = 4 device px = 1.333 pt.")
    a("")
    a("## SL rulings applied (Pass 11 §6, M1-07 rulings 2026-11-26)")
    a("- **R1** status bar hidden. If a top inset is still reported and 364 pt no longer fits, the footer row moves to the opposite side bar, bottom-aligned with row 5; the 5 rows (312 pt) stay centred in the thumb bar. Drawn as device-sheet panels E/F; checker enforces it.")
    a("- **R2** bottom inset 21 pt: safe heights 372 (15/16), 369 (14), 381 (16 Pro) pt.")
    a("- **R3** party targets: column rows 1–4 = party in order, row 5 = ALL for group spells/items else empty. Sprites at x 208, y 8/48/88/128 (24×32) are secondary targets padded to 33×33 game px (x−4, y−1) = 44×44 pt at ×4, 9.33 pt apart vertically.")
    a("- **A-03** REPEAT/SPEED: see the A-03 section below (LOCKED).")
    a("- **R4** boxes are modal: while a tutorial/battle box is up, the whole safe area is one advance target (CONFIRM), the tap is consumed, and every column row is inert. Commands enable after the last box closes.")
    a("- **Q1** tap counts: tap on a non-highlighted item = move cursor; tap on the highlighted item = CONFIRM. FIGHT on the default target = 2 taps; any other target = 3.")
    a("- **Greyed controls / error SFX** (decisions log 2026-11-26 10:56 PT item 4, 10:59 PT, and 11:12 PT): `cmd_call`, `a03_repeat`, greyed `foot_page_l`/`foot_page_r`, field-only items (BEDROLL and similar), RUN greyed vs bosses and scripted fights, and 0-charge spell rows keep the cursor-move-on-tap behaviour (Q1). CONFIRM on them plays `sfx_error` (`assets/audio/sfx/sfx_error.wav`, 80 ms, M1 final per log 11:12 PT) and does nothing else.")
    a("")
    a("## Device sheet (iPhone 15/16): command select, normal and R1 fallback")
    for p in M.device_sheet("iphone15"):
        if p.key in ("A", "E"):
            a(f"### {p.title}"); a(""); L.extend(table(p)); a("")
    a("Panels B (cutout right), C/D (left-hand column) and F (R1 fallback, left-hand) mirror these; their rects are in `devices.md` and the SVG.")
    a("")
    for name, panels in M.screens().items():
        a(f"## {name}")
        for p in panels:
            a(f"### {p.title}")
            if p.box_text: a(f"Box: `[{p.box_text[0]}]` " + " / ".join(f"\"{x}\"" for x in p.box_text[2]) + " (Pass 7 §7 Ch 1, exact)")
            a(""); L.extend(table(p)); a("")
            if name == "battle-spell" and p.key == "A":
                a("0-charge row state (decisions log 2026-11-26 10:56 PT item 4): a row reading `STONE    0/2` is greyed; the cursor can land on it; CONFIRM = error sfx only. Not drawn as a separate screen in this batch.")
                a("")
    a("## A-03 REPEAT and SPEED (LOCKED: Pass 11 §6 touch layout + button table, Pass 11 §7 battle engine; decisions log A-03)")
    a("- **Placement (UI/UX owns the pt numbers, Pass 11 §6):** opposite side bar from the thumb column, top-aligned with row 1. `a03_repeat` REPEAT ≥ 56 pt; 8 pt below, `a03_speed` SPEED ≥ 44 pt, a cycling toggle 1x → 2x → 4x → 1x that shows its value. Both swap bars in left-hand mode. The CC-01 column is unchanged (not a 6th row).")
    a("- **iPhone 15/16 rects:** right-hand: REPEAT 59, 4, 188.33×56 pt; SPEED 59, 68, 188.33×44 pt (end y 112). Left-hand: same y at x 604.67. "
      "**R1 fallback** (top inset 20): REPEAT y 40–96, SPEED y 104–148, footer y 308–352 pt, all in the opposite bar: 160 pt clear between SPEED and the footer. All checker-verified (`battle-repeat-speed.svg` G/H, device sheet E/F).")
    a("- **States:** REPEAT live at command entry from round 2. **Greyed** on round 1 and after any round where the party changed (revive, join, removal): grey fill, label says why, cursor can land, CONFIRM = error sfx only, no state change. Greyed outside command entry (lists, targeting). Inert while a modal box is up (R4). SPEED live in every battle state except a modal box; it also lives in Options (Pass 11 §6).")
    a("- **REVIEW state** (tap REPEAT at command entry; pad: SNES-position Y = left face, Godot `JOY_BUTTON_X`; key R):")
    a("  - The thumb column becomes the queue: rows 1–4 = party members in order, each showing **name** (line 1), **prefilled command ▸ target** (line 2), and a **fallback flag** in amber (line 3) when the bible's fallback changed it. Row 5 empty.")
    a("  - Fallback flags (Pass 11 §6): `⚠ RETARGET: <old> gone → default` (dead/missing target → the command's default target); `⚠ FALLBACK: <reason> → FIGHT` (short on MP/charges, out of the item, tired companion, TUNEBELL used, RUN disabled → FIGHT on the default target). A KO'd member's row is greyed with `KO: skipped`.")
    a("  - **Confirm:** REPEAT turns into `REPEAT ✓` (highlighted, same rect). Second tap on it runs the round; CONFIRM (pad `JOY_BUTTON_A`, keys Enter/Z) does the same. Nothing runs without it: no auto-battle (Pass 11 §6, §7).")
    a("  - **Change a member:** tap that member's row (highlights), tap again to edit: that member's normal command entry opens (FIGHT/SPELL/CALL/ITEM/RUN, one level deep), then returns to REVIEW.")
    a("  - **Cancel:** footer BACK leaves REVIEW, discards the prefilled queue, returns to command entry for the first member who can act. PAGE_L/PAGE_R greyed (≤ 4 members fit one page).")
    a("  - In-image: queued targets are not marked in this batch (the in-image window layout isn't in the bible). PROPOSAL for later: a small per-member marker on each queued target.")
    a("- **Engine (Pass 11 §7):** REPEAT builds a normal queue and goes through the same validation and combo check; SPEED is presentation-only (same seed + inputs = same battle).")
    a("- **A-04 (Pass 7 §4):** whispers dismiss 90 frames after the line finishes typing. Affects the text-advance spec later, not this batch.")
    a("")
    a("## Behaviour notes")
    a("- **Row text (C2, LOCKED, Pass 11 §6):** spell row = name padded to 8, a space, current/max charges (`STONE    3/4`, 12 chars). "
      "Item row = name padded to 8, then `:` and a 2-digit right-aligned count (`DRAUGHT : 9`, 11 chars). Stacks cap at 99 (`DRAUGHT :99`). "
      "Worst case 12 chars = 96n px: iPhone 15/16 and 14 n=5 (480 px in 517/541 px; 13.3 pt glyph); 16 Pro n=4 (384 in 413 px; 10.7 pt glyph); "
      "iPhone 11 n=3 (288 in 368 px; 12 pt); Windows 1080p touch column n=2 (192 in 224 px; 16 DIP).")
    a("- " + F1_TEXT)
    a("- **SPELL:** STONE (1 foe) → enemy target step. BRACE (self) → CONFIRM casts with no target step. Sheet shows {HERO}'s Lv 1 pool as 2/2 (Pass 12 §5). "
      "A row reading `STONE    0/2` is greyed; the cursor can land on it; CONFIRM = error sfx only (decisions log 2026-11-26 10:56 PT item 4). Token spells (♪, Pass 6 §2) use the same rows; the ♪ glyph is Pixel Art's.")
    a("- **ITEM:** rows = ITEMS page (16 kinds × 9, Pass 9 §2), 5 per page; PAGE_L/PAGE_R live only when there's another page, else greyed. "
      "Field-only items (BEDROLL, CAMPKIT) are greyed in battle; the cursor can land on them, CONFIRM = error sfx only (C3, LOCKED; decisions log 10:56 PT item 4 / 10:59 PT). Ally items → party target (R3). Bag contents/counts on the sheets are examples.")
    a("- **RUN (C4, LOCKED):** greyed in place against bosses AND scripted fights (the sheets mark scripted fight 1 with `data-scripted`); RUN% stays 0 as a backstop (Pass 12 §2). "
      "The row is never removed, so the column never reflows under a thumb. Cursor can land on it; CONFIRM plays `sfx_error` and does nothing else. 2-frame row shake and optional light iOS haptic remain feedback PROPOSAL. "
      "No message box for bosses (a box is modal and costs a tap; R4). Scripted fight 1 also has the locked box \"RUN won't work here. / Finish the job.\" (Pass 7 §7).")
    a("- **Companions (C1, LOCKED):** 16×16 at x 236, a 4 px gap from the owner's sprite (x 208–231); last pixel x 251 (exclusive end 252) inside 256. Not touch targets. y PLACEHOLDER.")
    a("- **CALL:** greyed when no companion is ready (tired counter, Pass 11 §7); same feedback as RUN.")
    a("- **BACK** = CANCEL: target → list → command → previous party member, matching CANCEL (pad `JOY_BUTTON_B`, keys Esc/X).")
    a("- **Empty rows** have no hit area. Secondary in-image targets exist only for sprites; in-image list/command windows aren't in the bible yet, so they are not drawn (when they're locked, their rows become padded secondary targets).")
    a("- **Breadcrumb** in the empty bar (\"FIGHT ▸ choose target\"): non-interactive, PROPOSAL; needs SL OK (UI text outside the image).")
    a("")
    a("## Battle screen rulings (decisions log 2026-11-26; Pass 11 §3/§4/§6)")
    a("- **Message box (G-04 / QC-003):** top-left at game px **(8,8), 144×32** (PLACEHOLDER size). 2 lines, ≤ 16 chars each (Pass 11 §4): actor on line 1, command/skill/item on line 2 "
      "(`EDRIC` / `ATTACK`, `WARDEN` / `TOLL`, `EDRIC` / `DRAUGHT`). Never covers a party sprite (x ≥ 208) or a damage number. No touch (non-interactive; drawn as `no-touch-msgbox`). "
      "Supersedes any bottom placement (the earlier (8,176,144,40) idea is dropped; the Pass 11 §4 text box at (8,160) stays for dialogue).")
    a("- **Enemy formation slots:** top-left on the 16 px grid, left of x 160, **y ≥ 48**, bottom ≤ y 160. "
      "`data/battle/formation_slots.csv` is the source of truth (BIBLE, Pass 7 §7 Ch 1); the engine reads positions from the CSV. "
      "The sheets show the **ROAD_TUTORIAL** formation: two DUNERATs at **(32,80)** and **(96,80)**, 32×32. "
      "Tap frames = the sprite padded 2 px = `img_enemy_0` 30,78,36,36 and `img_enemy_1` 94,78,36,36. "
      "The earlier placeholder slots (16,48), (64,64), (112,96) and the padded example (14,46,36,36) are corrected (decisions log 12:04 PT). "
      "Checker fails any enemy above y 48, right of x 160, off-grid, or touching either box.")
    a("- **Bell Warden (QC-002):** frame at **(48,64), 64×64** (`formation_slots.csv` WARDEN_1). Tap target = the **full frame (48,64,64,64), no padding** (≥ 85 pt at ×4@3x). "
      "Live only in the enemy target step (after QC-001's target step exists); a tap on the highlighted target = CONFIRM, a tap on another target moves the highlight (Q1). Sheet: `battle-targeting.svg` panel E.")
    a("  - The earlier Warden / portrait-window overlap note is **moot**: battle has no portrait window (ruling below). Warden stays at (48,64); no backdrop rev.")
    a("- " + qc008_text())
    a("- **No portraits in battle (SL, decisions log 2026-11-26 09:34 + 09:38 follow-ups; Pass 11 §4 text box, Pass 11 §6):** character speech in battle goes through the G-04 message box (8,8,144,32): "
      "**speaker name on line 1, the speech (≤ 16 chars) on line 2, no portrait**. Portrait dialogue (the 28×3 box with portrait window/art/tag) is field-only, before or after a fight. "
      "Battle panels draw **no** portrait window, portrait art or portrait tag region (the earlier workaround that made them no-touch only while a box was up is reverted: they don't exist in battle).")
    a("  - **Scope (SL 09:38):** the rule covers character speech only. **SYSTEM tutorial boxes** (Pass 7 §7, scripted fight 1) have no portrait and stay in the modal Pass 11 §4 28×3 text box (8,160) during the tutorial fight (R4). "
      "Example kept as is: `battle-modal-box.svg` B, SYSTEM \"Tap SPELL, then STONE. / Earth. Costs 1 charge. / Inns refill charges.\"")
    a("  - **Ottilie (Ch 7 Colossus, Pass 7 §7 script + Pass 8 boss row, SL 09:38):** `OTTILIE` / `Hit the silence!` (16 chars), message box, no portrait; it ties to the silent open beat (Pass 10 §6). "
      "Replaces \"Hit between / the tolls!\". **Pending a possible veto from Brad** (edits a Pass 8 line). Sheet: `battle-run-blocked.svg` C (boss placeholder at the Warden rect).")
    a("  - **Tobin (Ch 1, SL 09:38):** \"Rats in the grain sacks. / Earn your geld, {HERO}.\" moves to a **field** portrait box at the grain wagon, just before scripted fight 1 starts. It is not on any battle sheet.")
    a("  - Checker: FAILS any battle panel with a portrait region or a box carrying a portrait; any battle 28×3 box whose tag isn't SYSTEM (speech must use the message box); "
      "any message box not exactly 2 lines (upper-case speaker/actor on line 1, ≤ 16 chars each) or with overflow copy; any text box over 3 × 28.")
    a("- **Game over (G-02, M41):** WAKE AT CHECKPOINT and LOAD SAVE are side-bar column **rows 1 and 2**, each 188.33×56 pt (iPhone 15/16) with the 8 pt gap, same rects as battle command rows 1–2. "
      "No footer, no REPEAT/SPEED. Tap on the highlighted row = CONFIRM; tap on the other = move highlight; keyboard/pad CONFIRM picks the highlighted row. "
      "Both rows inactive until the **4.0 s** input gate (M41's first bar line); taps elsewhere are ignored, and there is no tap-anywhere. Picking an option fades M41 over 0.5 s (PLACEHOLDER). "
      "Victory (M40) is different: tap anywhere or CONFIRM after its 3.0 s gate. Sheet: `battle-game-over.svg` A (before gate) / B (after).")
    a("- **Sprite anchoring:** battle party frames anchor by the frame's top-left corner at the R3 position (208, y); the battle pivot (12,31) (Pixel Art rev 3b QA) is frame-local, so a pivot-anchored sprite sits at (220, y+31). Never place a pivot at (208, y).")
    a("- **Draw order:** both battle backdrop layers (far, then near) always draw behind every sprite and all UI (rev 4 QA rule); then enemies, party + companions, number pops, then the message box / text box.")
    a("")
    a("## Resolved (decisions log, Pass 11 §6)")
    a("- Batch-2 rulings: C1 companions x 236 (revises x 232); C2 row formats; C3 field-only greyed, CONFIRM = error sfx; C4 RUN greyed vs bosses and scripted fights.")
    a("- K1/P1/F1 rulings: paging Q/E, arrows + WASD move; pad MENU top / REPEAT left (SNES X/Y positions); MENU key C; F1 side-bar font scale approved. Maps: `docs/ui/input-parity.md` and `docs/ui/spec/input-map.json` (both LOCKED).")
    a("")
    a("## Needs on-device checks (Brad / QC / TestFlight)")
    a("- Live `DisplayServer.get_display_safe_area()` with the status bar hidden, both landscapes, iPhone 15/16 and 16 Pro, current iOS: does the top inset stay 0? (R1)")
    a("- Miss rate on 44 pt party sprite targets at 9.33 pt spacing and on the bottom-right footer; thumb reach to the opposite-bar footer in the R1 fallback.")
    a("- Bottom-edge swipe deferral over the footer (4 pt above the home-indicator inset).")
    a("- **F1 (SL-required):** legibility of the 16 Pro ×4 row glyphs (10.7 pt) on the first TestFlight build; also confirm no blur/shimmer (nearest-neighbour, whole-px origins) on device.")
    a("- Error shake/haptic feel on greyed RUN/CALL; modal-box tap consumption (no tap leaks to the column).")
    a("- error SFX loudness and feel on iPhone speaker; owner Brad/QC")
    a("- Pixel-exact ×4 / ×5 / ×3 rendering and ≤ 1 frame tap latency.")
    a("- **QC-008 target cursor (SL-required, decisions log 12:04 PT and 12:10 PT):** readability of the 2 px navy brackets at ×3 and ×4 on sand and on Mist (Brad or QC).")
    open(os.path.join(UI, "spec", "battle.md"), "w").write("\n".join(L) + "\n")


def devices_md():
    L = []; a = L.append
    a("# Device layout sheets (M1 device list)")
    a("")
    a(f"Generated by `docs/ui/tools/gen_specs.py`. Bible md5 {BIBLE_MD5} ({BIBLE_LINES} lines), cited by Pass and §: Pass 11 §2 (scale from the live safe area; Display Zoom unsupported; both landscapes), "
      "Pass 11 §6 (column CC-01, M1-07 rulings), CC-02 (iPhone 15/16 lead, iPhone 11 = 60 fps floor). Runtime always uses the live safe area; these are worked examples.")
    a("")
    a("Sheets: `docs/ui/layouts/iphone15-landscape-battle.svg`, `iphone16pro-landscape-battle.svg`, `iphone11-landscape-battle.svg`, `windows-1080p-landscape-battle.svg` (+ `.png`).")
    a("")
    a("| Device | px @ | pt | insets L/R/T/B pt | safe pt | scale | image px | side bar pt | column w pt | footer btn w pt | 364 pt slack |")
    a("|---|---|---|---|---|---|---|---|---|---|---|")
    for did in ("iphone15", "iphone16pro", "iphone14", "iphone11", "win1080"):
        d = M.DEVICES[did]; p = M.device_sheet(did)[0] if did != "iphone14" else M.build_panel(M.Panel("A", "", d), M.cmd_rows())
        if not p.col: p = M.device_sheet(did)[1]
        S = d.s; c = p.col
        a(f"| {d.name} | {d.px[0]}×{d.px[1]} @{S}x | {d.pt[0]}×{d.pt[1]} | {'/'.join(map(str, d.insets))} | {f(p.safe[2]/S)}×{f(p.safe[3]/S)} | ×{p.k} | "
          f"{p.img[2]}×{p.img[3]} | {f(p.rb[2]/S)} | {f(c['rows'][0][2]/S)} | {f(c['footer'][0][2]/S)} | {f(p.safe[3]/S - M.COL_PT)} |")
    a("")
    a("- **iPhone 16 Pro ×5:** 1280×1120 in a 2250×1143 px safe area; side bars 161.67 pt; column 153.67 pt; footer buttons 45.67 pt (1.67 pt over the 44 pt floor, the tightest of any device); 17 pt vertical slack. "
      "In-image targets get bigger at ×5: 1 game px = 1.667 pt, so a 33 px padded party target is 55 pt.")
    a("- **iPhone 11 (@2x, ×3):** 768×672 px image; 208 pt bars; 29 pt vertical slack. 1 game px = 1.5 pt; party target 49.5 pt. Notch, not island.")
    a("- **iPhone 14 (not a sheet):** 5 pt slack, the smallest of the phones; footer 60 pt.")
    a("- **R1 fallback (iPhone 15/16, top 20 pt):** safe 734×352 pt; ×4 still fits (896 ≤ 1056 px); rows 312 pt centred in the thumb bar (y 40–352 pt); footer in the opposite bar at y 308–352 pt.")
    a("- **Windows 1080p:** ×4, 448 px pillarbox each side, 92 px letterbox. **Default: no touch column** (keyboard/gamepad; Pass 11 §6). "
      "**Touchscreen PC:** column width capped at **240 DIP** (`PC_COL_MAX_PT`; LOCKED, SL approval in the decisions log) so it doesn't become a 440 px slab. "
      "Showing the column in the right bar after the first touch event and hiding it on the next key/pad input is still a PROPOSAL; rows 56 DIP, footer 74 DIP buttons. In-image targets also work (Pass 11 §6: on PC touchscreens both surfaces work): "
      "a 36 game px padded enemy is 144 px. CL: ThumbBarLayout must apply the 240 DIP cap (it used the full bar width at d65af74).")
    a("- **Orientation (iOS):** cutout-left = `UIInterfaceOrientation.landscapeRight`; cutout-right = `landscapeLeft`. Insets are symmetric on every listed iPhone, so no rect changes on rotation; only the cutout drawing flips. "
      "Godot: `window/handheld/orientation = 4` (sensor landscape) is already set. PC has no orientation.")
    a("- " + F1_TEXT)
    a("- **On-device (F1):** 16 Pro ×4 glyph legibility (10.7 pt) on the first TestFlight build.")
    a("")
    for did in ("iphone15", "iphone16pro", "iphone11", "win1080"):
        d = M.DEVICES[did]
        a(f"## {d.name}")
        for p in M.device_sheet(did):
            a(f"### {p.title}"); a(""); L.extend(table(p)); a("")
    open(os.path.join(UI, "spec", "devices.md"), "w").write("\n".join(L) + "\n")


def schema_example():
    import json
    p = M.device_sheet("iphone15")[0]; S = p.device.s; sx, sy = p.safe[0], p.safe[1]
    def rr(r): return [round((r[0]-sx)/S, 2), round((r[1]-sy)/S, 2), round(r[2]/S, 2), round(r[3]/S, 2)]
    doc = {"schema": "hollowing.ui.layout", "version": 1, "device": "iphone15", "status": "PROPOSAL",
           "source": "docs/ui/layouts/iphone15-landscape-battle.svg",
           "reference": {"screen_px": list(p.device.px), "px_per_pt": S, "insets_pt": dict(zip("lrtb", p.device.insets)),
                         "safe_pt": [p.safe[2]/S, p.safe[3]/S], "scale": p.k},
           "screens": {"battle": {"hand": "right", "states": {"command": {"targets": [
               {"id": t.id, "action": ("CONFIRM_ROW" if t.id.startswith("cmd_") else
                                       {"foot_page_l": "PAGE_L", "foot_page_r": "PAGE_R", "foot_back": "CANCEL",
                                        "a03_repeat": "REPEAT", "a03_speed": "SPEED"}[t.id]),
                "slot": (["cmd_fight","cmd_spell","cmd_call","cmd_item","cmd_run"].index(t.id) if t.id.startswith("cmd_") else None),
                "anchor": anchor_key(p, t), "rect_pt": rr(t.px), "min_pt": t.min_pt,
                "bible": ("Pass 11 §6 A-03" if t.id.startswith("a03_") else None)}
               for t in p.targets]}}}}}
    for t in doc["screens"]["battle"]["states"]["command"]["targets"]:
        for k in [k for k, v in t.items() if v is None]: del t[k]
    return json.dumps(doc, indent=2, ensure_ascii=False)


def anchor_key(p, t):
    if t.id.startswith("a03_"): return "opposite_bar"
    if t.kind == "secondary": return "image"
    return "thumb_bar"


battle_md(); devices_md()
def input_map_json():
    import json
    return json.dumps({"schema": "hollowing.ui.input_map", "version": 1, "status": "LOCKED",
                       "source": "Bible Pass 11 §6 (button table, physical mapping P1); decisions log: SL rulings on M1-07 batch 2, K1/P1/F1",
                       "pad_snes_note": "Pass 11 §6 table letters = SNES positions: A right, B bottom, X top, Y left",
                       "pad_godot_note": "Godot 4 JoyButton (positional SDL): A bottom, B right, X left, Y top. Default layout = Xbox/PlayStation/Deck. "
                                         "nintendo_godot = Nintendo-layout override (CONFIRM/CANCEL only). Options toggle swaps CONFIRM/CANCEL on any pad.",
                       "actions": M.INPUT_MAP}, indent=2, ensure_ascii=False)


def input_parity_md():
    I = M.INPUT_MAP; L = []; a = L.append
    phys = {"JOY_BUTTON_A": "bottom face", "JOY_BUTTON_B": "right face", "JOY_BUTTON_X": "left face", "JOY_BUTTON_Y": "top face"}
    xbox = {"JOY_BUTTON_A": "Xbox A / PS Cross / Deck A", "JOY_BUTTON_B": "Xbox B / PS Circle / Deck B", "JOY_BUTTON_X": "Xbox X / PS Square / Deck X",
            "JOY_BUTTON_Y": "Xbox Y / PS Triangle / Deck Y", "JOY_BUTTON_LEFT_SHOULDER": "LB / L1", "JOY_BUTTON_RIGHT_SHOULDER": "RB / R1",
            "JOY_BUTTON_START": "Menu / Options", "JOY_BUTTON_BACK": "View / Share"}
    touch = {
        "UP": "Field: virtual D-pad, left bar. Menus/battle: tap a row to move the cursor (Q1)",
        "CONFIRM": "Tap the highlighted row/target (CC-01, Q1). Field: A button, right bar. Text: tap anywhere; modal boxes consume the tap (R4)",
        "CANCEL": "Footer BACK (CC-01). Field: B button. Text: hold anywhere = speed up, never skips hold boxes",
        "MENU": "Field: MENU button, right bar",
        "PAGE_L": "Footer PAGE_L / PAGE_R (CC-01); greyed when there's no other page",
        "PAUSE": "App backgrounded = pause + suspend save (Pass 11 §2). On-screen control not yet placed (field HUD sheet)",
        "REPEAT": "REPEAT button, opposite bar, ≥ 56 pt; tap at command entry = REVIEW; REPEAT ✓ = run; greyed on round 1 / after a party change (A-03)",
        "SPEED": "SPEED toggle, opposite bar, ≥ 44 pt, 1x→2x→4x, shows value; also in Options (A-03)",
    }
    a("# Input parity: abstract actions × touch / gamepad / keyboard — LOCKED")
    a("")
    a("Generated by `docs/ui/tools/gen_specs.py` from `ui_model.INPUT_MAP`; machine copy `docs/ui/spec/input-map.json`, checked by `check_layout.py` against its own expected map. "
      f"Bible md5 {BIBLE_MD5} ({BIBLE_LINES} lines). Sources: Pass 11 §6 (abstract actions, button table, physical mapping P1, rebindable, no mouse, touch layouts, A-03), "
      "Pass 11 §2 (latency ≤ 1 frame), decisions log (SL rulings on M1-07 batch 2; K1/P1/F1). Every cell is LOCKED.")
    a("")
    a("**Two naming schemes; never mix them.** Column **P11 letter** uses the Pass 11 §6 table letters, which are SNES button *positions* "
      "(A = right, B = bottom, X = top, Y = left); exception: A/B (CONFIRM/CANCEL) follow each platform's convention, so on default pads they sit bottom/right, and only Nintendo-layout pads keep SNES A/B positions. Column **Godot index** is the Godot 4 `JoyButton` constant, which is positional SDL naming "
      "(`JOY_BUTTON_A` = bottom, `_B` = right, `_X` = left, `_Y` = top). So SNES X (MENU) = `JOY_BUTTON_Y`, and SNES Y (REPEAT, A-03) = `JOY_BUTTON_X`. "
      "Keyboard X (CANCEL) is a key, unrelated to either.")
    a("")
    a("| Action | Touch (phone) | P11 letter (SNES pos.) | Physical (default pads) | Godot index (default) | Godot index (Nintendo layout) | Keyboard (rebindable) |")
    a("|---|---|---|---|---|---|---|")
    a(f"| UP / DOWN / LEFT / RIGHT | {touch['UP']} | D-pad | D-pad, left stick | `JOY_BUTTON_DPAD_*` (+ left stick axes) | same | Arrows **and** WASD (one map, no presets) |")
    for k in ("CONFIRM", "CANCEL", "MENU", "PAGE_L", "PAGE_R", "PAUSE", "REPEAT", "SPEED"):
        v = I[k]; sn = v["pad_snes"]; g = v["pad_godot"]
        ph = f"{phys[g]} ({xbox[g]})" if g in phys else xbox[g]
        nin = f"`{v['nintendo_godot']}`" if "nintendo_godot" in v else "same"
        keys = " / ".join(f"**{x}**" if not x.startswith("Escape (") else "**Esc** (field only, nothing open)" for x in v["keys"]).replace("**Escape**", "**Esc**")
        tch = touch.get(k, touch["PAGE_L"] if k == "PAGE_R" else "")
        a(f"| {k} | {tch} | {sn} | {ph} | `{g}` | {nin} | {keys} |")
    a("")
    a("## Rules")
    a("- **CONFIRM/CANCEL swap** only on Nintendo-layout pads (CONFIRM = right face, Nintendo A → `JOY_BUTTON_B`) and via the Options toggle. MENU, REPEAT, PAGE, PAUSE, SPEED never swap. The CL's existing Nintendo branch in `input_bindings.gd` matches this.")
    a("- **Hold CANCEL** (pad or key) = speed text; never skips hold boxes (Pass 11 §6).")
    a("- **Esc** = CANCEL whenever anything is open (menu, list, target step, REVIEW); PAUSE only in the field with nothing open. In battle Esc never pauses.")
    a("- **Movement:** arrows and WASD are both live by default; no presets. No key is bound to two actions (checked), except the ruled Esc CANCEL/PAUSE context split.")
    a("- **Glyphs** show the platform's own label for the physical button, following the swap toggle.")
    a("- **Touch never needs a gamepad** (Pass 11 §6). Every battle flow completes with taps; BACK at every step. In REVIEW, CONFIRM also runs the round and CANCEL leaves review.")
    a("- **Mouse:** never required. Clicks map like taps; no hover-only UI.")
    a("- **Latency:** ≤ 1 frame input → action (Pass 11 §2). Touch rows fire on touch-up inside the same target (PROPOSAL).")
    a("")
    a("## Needs hardware")
    a("- Nintendo-layout detection (Switch Pro / 8BitDo in Nintendo mode) on real pads; until verified the default layout applies and the Options swap covers it.")
    return "\n".join(L) + "\n"


open(os.path.join(UI, "spec", "input-map.json"), "w").write(input_map_json() + "\n")
open(os.path.join(UI, "input-parity.md"), "w").write(input_parity_md())
open(os.path.join(UI, "spec", "layout-schema.example.json"), "w").write(schema_example() + "\n")
print("wrote spec/battle.md, spec/devices.md, spec/layout-schema.example.json, spec/input-map.json, input-parity.md")
