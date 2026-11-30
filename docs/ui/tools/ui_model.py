"""UI layout model (M1-07 batch 2). Single source of truth for every sheet, spec and the
layout JSON proposal. Device geometry in device px; pt = px / S (iOS @2x/@3x; PC: 1 pt = 1 DIP
at 100% scaling). Game px -> device px = xK. Mirrors the Code Lead's IntegerScaler and
ThumbBarLayout (src/display/). Bible refs: Pass 11 §2 (display), §4 (text layout), §6 (input).
Placeholder positions are marked PLACEHOLDER; SL-locked ones cite the ruling."""
from dataclasses import dataclass, field

BASE = (256, 224)
ROW_PT, GAP_PT, FOOTER_PT, ROWS, MARGIN_PT, MIN_PT = 56, 8, 44, 5, 8, 44
COL_PT = ROWS * ROW_PT + (ROWS - 1) * GAP_PT + GAP_PT + FOOTER_PT   # 364 (CC-01)
ROWS_ONLY_PT = ROWS * ROW_PT + (ROWS - 1) * GAP_PT                 # 312 (R1 fallback)
PC_COL_MAX_PT = 240   # LOCKED (SL, decisions log 2026-11-26): 240 DIP column cap on touchscreen PCs


@dataclass
class Device:
    id: str
    name: str
    px: tuple
    s: int                 # px per pt
    insets: tuple          # L, R, T, B in pt (landscape)
    platform: str          # ios | pc
    cutout: str            # island | notch | none
    note: str = ""

    @property
    def pt(self): return (self.px[0] // self.s, self.px[1] // self.s)


# Apple UIKit landscape safeAreaInsets, iOS 17/18 (simulator-measured; useyourloaf.com screen-size
# posts, safearea tables). Bottom 21 pt per SL ruling R2 (Pass 11 §2 / §6).
DEVICES = {
    "iphone15": Device("iphone15", "iPhone 15/16 (non-Pro), LEAD", (2556, 1179), 3, (59, 59, 0, 21), "ios", "island"),
    "iphone16pro": Device("iphone16pro", "iPhone 16 Pro", (2622, 1206), 3, (62, 62, 0, 21), "ios", "island"),
    "iphone11": Device("iphone11", "iPhone 11 (60 fps floor)", (1792, 828), 2, (48, 48, 0, 21), "ios", "notch"),
    "iphone14": Device("iphone14", "iPhone 14 / 13", (2532, 1170), 3, (47, 47, 0, 21), "ios", "notch"),
    "win1080": Device("win1080", "Windows 1080p (100% scaling)", (1920, 1080), 1, (0, 0, 0, 0), "pc", "none"),
}
# R1 fallback scenario: device reports a 20 pt landscape top inset (iOS 26 behaviour seen on
# the iPhone 17 family). Same device, different live safe area.
R1_TOP_PT = 20


def safe_px(d: Device, top_override=None):
    l, r, t, b = d.insets
    if top_override is not None: t = top_override
    s = d.s
    return (l * s, t * s, d.px[0] - (l + r) * s, d.px[1] - (t + b) * s)


def scale_for(safe): return min(safe[2] // BASE[0], safe[3] // BASE[1])


def image_px(safe, k):
    w, h = BASE[0] * k, BASE[1] * k
    return (safe[0] + (safe[2] - w) // 2, safe[1] + (safe[3] - h) // 2, w, h)


def bars(safe, img):
    left = (safe[0], safe[1], img[0] - safe[0], safe[3])
    right = (img[0] + img[2], safe[1], safe[0] + safe[2] - img[0] - img[2], safe[3])
    return left, right


def _col_x(bar, s, hand, cap_pt=None):
    m = MARGIN_PT * s
    w = bar[2] - m
    if cap_pt: w = min(w, cap_pt * s)
    x = bar[0] + m if hand == "right" else bar[0] + bar[2] - m - w
    # right bar: margin on its image (left) side, flush to the safe edge on the outside.
    if hand == "right": x = bar[0] + bar[2] - w if cap_pt else bar[0] + m
    else: x = bar[0]
    return x, w


def column(d: Device, safe, img, hand, fallback=False):
    """Returns dict(rows=[5 rect], footer=[3 rect], rows_bar, footer_bar). ThumbBarLayout math."""
    s = d.s; gap = GAP_PT * s
    lb, rb = bars(safe, img)
    rows_bar = rb if hand == "right" else lb
    foot_bar = (lb if hand == "right" else rb) if fallback else rows_bar
    cap = PC_COL_MAX_PT if d.platform == "pc" else None
    x, w = _col_x(rows_bar, s, hand, cap)
    h = (ROWS_ONLY_PT if fallback else COL_PT) * s
    y = rows_bar[1] + (rows_bar[3] - h) // 2
    rows = []
    for i in range(ROWS):
        rows.append((x, y, w, ROW_PT * s)); y += (ROW_PT + GAP_PT) * s
    if fallback:
        fx, fw = _col_x(foot_bar, s, "left" if hand == "right" else "right", cap)
        fy = rows[-1][1] + rows[-1][3] - FOOTER_PT * s     # bottom-aligned with row 5
    else:
        fx, fw, fy = x, w, y
    bw = (fw - 2 * gap) // 3
    foot = [(fx + i * (bw + gap), fy, bw, FOOTER_PT * s) for i in range(3)]
    return dict(rows=rows, footer=foot, rows_bar=rows_bar, foot_bar=foot_bar)


# ---------------- battle scene (game px) ----------------
# Locked dialogue layout, Pass 11 §4.
BOX = (8, 160, 240, 56); TEXT_AREA = (16, 168, 224, 40); PROMPT = (232, 208, 8, 8)
PORTRAIT_WIN = (8, 96, 56, 64); PORTRAIT_ART = (16, 104, 40, 48); TAG = (72, 160, 96, 8)
# Party: SL ruling R3 (Pass 11 §6): leader top-left x 208, y 8; then y 48, 88, 128 (40 px pitch);
# 24x32 battle sprites (Pass 11 §3). Companions 16x16 at x 236, a 4 px gap from the owner (C1, Pass 11 §6;
# owner ends at x 231, companion at x 251). Companion y PLACEHOLDER.
PARTY_NAMES = ["{HERO}", "NELL", "SEFA", "OTTILIE"]   # Pass 3 party; Ch 1 has {HERO} (EDRIC) alone
PARTY = [(PARTY_NAMES[i], (208, 8 + 40 * i, 24, 32)) for i in range(4)]
COMPANIONS = [(f"c{i+1}", (236, 16 + 40 * i, 16, 16)) for i in range(4)]
# Party padded secondary target: 33x33 game px (= 44 pt at x4@3x, the tightest phone).
PARTY_PAD = lambda r: (r[0] - 4, r[1] - 1, 33, 33)
# Battle message box (G-04, decisions log QC-M1 spec gaps + G-02 detail; PLACEHOLDER size): top-left,
# 2 lines <= 16 chars, actor line 1, command line 2. Never covers a party sprite (x >= 208) or a number.
MSG_BOX = (8, 8, 144, 32)
ENEMY_MIN_Y = 48               # G-04: formation slots start at y >= 48 (clear of MSG_BOX)
ENEMY_MAX_X = 160              # decisions log ruling (7): enemies left of x 160, 16 px grid
# ROAD_TUTORIAL (BIBLE, Pass 7 §7 Ch 1). data/battle/formation_slots.csv is the source of
# truth; the engine reads positions from the CSV. Sheets show this formation (not a placeholder).
ENEMY_SLOTS = [(32, 80, 32, 32), (96, 80, 32, 32)]
# Bell Warden 64x64 at (48,64): decisions log ruling (7) + 03:12 amendment; data/battle/formation_slots.csv WARDEN_1.
# QC-002: tap target = the full 64x64 frame, no padding.
WARDEN = (48, 64, 64, 64)
PAD2 = lambda r: (r[0] - 2, r[1] - 2, r[2] + 4, r[3] + 4)
# QC-002: boss (>= 64) tap frame = the full sprite, no padding. Small enemies: +2 px each side.
def tap_frame(g):
    return g if g[2] >= 64 else PAD2(g)
# QC-008: one 8x8 top-left corner tile, engine-flipped; brackets sit 1 px outside the tap frame.
# Tile origins are the same for both pulse frames; frame 2 draws 1 px further out inside the tile.
def cursor_corner_origins(tap):
    fx, fy, fw, fh = tap
    return {"tl": (fx - 4, fy - 4), "tr": (fx + fw - 4, fy - 4),
            "bl": (fx - 4, fy + fh - 4), "br": (fx + fw - 4, fy + fh - 4)}


# C2 menu text (Pass 11 §6, 93-glyph 8x8 font): spell row = name padded to 8, a space, cur/max charges;
# item row = name padded to 8, ':' and the count right-aligned in 2 digits. Stacks cap at 99.
FONT_PX = 8; ROW_TEXT_PAD_PT = 8
def spell_text(name, cur, mx):
    assert len(name) <= 8 and 0 <= cur <= mx <= 9
    return f"{name:<8} {cur}/{mx}"
def item_text(name, n):
    assert len(name) <= 8 and 0 <= n <= 99
    return f"{name:<8}:{n:>2}"
# F1 (LOCKED, decisions log; Pass 11 §6): side-bar font scale is independent of the image scale, a whole
# number, an integer multiple of the one x1 font sheet, nearest-neighbour, no hi-res redraw, glyph edges on
# whole device pixels.
FONT_SHEET = "menu8x8@1x"; FONT_FILTER = "nearest"
def glyph_origin(row_px, s, n):
    """Top-left of the first glyph cell in device px: 8 pt in from the row's left edge, vertically centred,
    floored to a whole device pixel (all later glyph edges are origin + i*8n, so also whole)."""
    x = row_px[0] + ROW_TEXT_PAD_PT * s
    y = row_px[1] + (row_px[3] - FONT_PX * n) // 2
    return (int(x), int(y))
def font_scale(row_px, s, nchars):
    """Largest integer scale n of the 8x8 font so nchars fit the row with 8 pt padding each side
    (and the glyph height fits the row). Native side-bar text, independent of the image scale."""
    pad = ROW_TEXT_PAD_PT * s
    n_w = (row_px[2] - 2 * pad) // (FONT_PX * nchars)
    n_h = (row_px[3] - 2 * pad) // FONT_PX
    return min(n_w, n_h)


def g2px(img, k, r): return (img[0] + r[0] * k, img[1] + r[1] * k, r[2] * k, r[3] * k)


@dataclass
class Target:
    id: str
    label: str
    action: str
    kind: str             # primary | secondary | advance
    px: tuple
    min_pt: int = MIN_PT
    state: str = "enabled"   # enabled | highlighted | disabled | inert
    game: tuple = None
    sprite: tuple = None     # game-px sprite the secondary target pads
    sub: str = ""            # small second label (e.g. charges)
    flag: str = ""           # A-03 review: fallback flag shown on the row
    text: str = ""           # C2 row string in the 8x8 font (lists)
    font_n: int = 0          # integer font scale used in the side bar
    glyph_px: tuple = ()     # F1: first glyph cell origin, whole device px


@dataclass
class Panel:
    key: str
    title: str
    device: Device
    island: str = "left"     # cutout side in this orientation: left | right
    hand: str = "right"
    fallback: bool = False
    mode: str = "command"
    touch_ui: bool = True    # False = PC default, no touch column
    targets: list = field(default_factory=list)
    enemies: list = field(default_factory=list)   # (name, game rect)
    box_text: list = None    # (tag, portrait?, lines) when a box is up; portrait must be False in battle (SL 09:34)
    msg: tuple = ("EDRIC", "ATTACK")   # G-04 message box lines (speaker/actor, line 2)
    msg_overflow: str = ""   # copy that doesn't fit the 2x16 message box (flagged, never rewritten)
    context: str = "battle"  # battle | field (portraits only on the field)
    crumb: list = None
    notes: list = field(default_factory=list)
    round: int = 2           # battle round shown (A-03: REPEAT greyed on round 1)
    party_changed: bool = False
    scripted: bool = False   # scripted fight (C4: RUN greyed in place)
    speed: str = "1x"
    gate: str = ""           # game over (G-02): "before" / "after" the 4.0 s input gate


def layout(p: Panel):
    d = p.device
    safe = safe_px(d, R1_TOP_PT if p.fallback else None)
    k = scale_for(safe); img = image_px(safe, k)
    return safe, k, img


def build_panel(p: Panel, rows_spec, foot_state=("disabled", "disabled", "enabled"),
                enemy_targets=False, party_targets=False, highlight_party=None):
    """rows_spec: list of up to 5 (id, label, action, state, sub) or None for an empty row."""
    safe, k, img = layout(p)
    p.safe, p.k, p.img = safe, k, img
    p.lb, p.rb = bars(safe, img)
    if not p.touch_ui:
        p.col = None; return p
    col = column(p.device, safe, img, p.hand, p.fallback); p.col = col
    for i, spec in enumerate(rows_spec):
        if spec is None: continue
        tid, lab, act, st, sub = spec[:5]
        t = Target(tid, lab, act, "primary", col["rows"][i], ROW_PT, st, sub=sub, flag=spec[5] if len(spec) > 5 else "")
        if tid.startswith(("spl_", "itm_")):
            t.text = sub
            t.font_n = font_scale(t.px, p.device.s, len(sub))
            t.glyph_px = glyph_origin(t.px, p.device.s, t.font_n)
        p.targets.append(t)
    if p.mode == "gameover":   # G-02: rows 1-2 only; no footer, no A-03, no tap-anywhere
        return p
    for (tid, lab, act), st, r in zip([("foot_page_l", "PAGE_L", "PAGE_L"), ("foot_page_r", "PAGE_R", "PAGE_R"),
                                       ("foot_back", "BACK", "CANCEL")], foot_state, col["footer"]):
        if st == "disabled" and tid in ("foot_page_l", "foot_page_r"):
            act = "none (greyed): error sfx"
        p.targets.append(Target(tid, lab, act, "primary", r, FOOTER_PT, st))
    # A-03 (LOCKED, Pass 11 §6 / §7): REPEAT (>= 56 pt) and SPEED cycle (>= 44 pt) in the OPPOSITE
    # side bar, top-aligned with row 1; both swap in left-hand mode; CC-01 column unchanged.
    # Coexists with the R1 fallback footer (bottom-aligned in the same bar). REPEAT re-queues every
    # member's previous command + target for REVIEW; the round runs on a 2nd tap on REPEAT or CONFIRM.
    # Greyed on round 1 and after any party change.
    opp = p.lb if p.hand == "right" else p.rb
    ox, ow = _col_x(opp, p.device.s, "left" if p.hand == "right" else "right",
                    PC_COL_MAX_PT if p.device.platform == "pc" else None)
    s_ = p.device.s; y1 = col["rows"][0][1]
    greyed = p.round == 1 or p.party_changed
    if p.mode == "review":
        rep_state, rep_lab, rep_sub = "highlighted", "REPEAT ✓", "tap again = run round"
        rep_act = "CONFIRM: run the reviewed round (2nd tap on REPEAT; CONFIRM does the same)"
    elif p.mode == "command" and not greyed:
        rep_state, rep_lab, rep_sub = "enabled", "REPEAT", "re-queue last round"
        rep_act = "REPEAT: fill every member's last command + target -> review state"
    else:
        rep_state, rep_lab = "disabled", "REPEAT"
        rep_sub = "round 1: greyed" if p.round == 1 else ("party changed: greyed" if p.party_changed else "command entry only")
        rep_act = "none (greyed): error sfx (" + rep_sub + ")"
    p.targets.append(Target("a03_repeat", rep_lab, rep_act, "primary", (ox, y1, ow, ROW_PT * s_), ROW_PT, rep_state, sub=rep_sub))
    p.targets.append(Target("a03_speed", f"SPEED {p.speed}", "SPEED: cycle 1x→2x→4x→1x (presentation only)",
                            "primary", (ox, y1 + (ROW_PT + GAP_PT) * s_, ow, FOOTER_PT * s_), FOOTER_PT, "enabled"))
    if p.scripted:   # C4: RUN greyed in place in scripted fights
        for t in p.targets:
            if t.id == "cmd_run":
                t.state, t.action = "disabled", "none (greyed): error sfx (RUN vs bosses and scripted fights, C4, Pass 11 §6; RUN% 0 backstop)"
    if enemy_targets:
        for i, (nm, g) in enumerate(p.enemies):
            st = rows_spec[i][3] if i < len(rows_spec) and rows_spec[i] else "enabled"
            pg = tap_frame(g)    # QC-002: boss frame = target, no padding; else +2 px
            p.targets.append(Target(f"img_enemy_{i}", nm, f"same as row {i+1} (secondary)", "secondary",
                                    g2px(img, k, pg), MIN_PT, st, game=pg, sprite=g))
    if party_targets:
        for i, (nm, g) in enumerate(PARTY):
            if i >= party_targets: break
            st = rows_spec[i][3] if rows_spec[i] else "enabled"
            pg = PARTY_PAD(g)
            p.targets.append(Target(f"img_party_{i}", nm, f"same as row {i+1} (secondary)", "secondary",
                                    g2px(img, k, pg), MIN_PT, st, game=pg, sprite=g))
    if p.mode == "modal":
        for t in p.targets:
            if t.kind != "advance": t.state = "inert"
        p.targets.append(Target("advance_any", "TAP ANYWHERE", "CONFIRM (advance box); hold = speed text; consumed",
                                "advance", safe, 0, "enabled"))
    return p


def cmd_rows(highlight="cmd_fight", run_disabled=False, call_disabled=True, all_inert=False):
    out = []
    for tid, lab in (("cmd_fight", "FIGHT"), ("cmd_spell", "SPELL"), ("cmd_call", "CALL"),
                     ("cmd_item", "ITEM"), ("cmd_run", "RUN")):
        st = "highlighted" if tid == highlight else "enabled"
        act = "cursor here; tap highlighted = CONFIRM"
        if tid == "cmd_call" and call_disabled:
            st, act = "disabled", "none (greyed): error sfx (no companion ready)"
        if tid == "cmd_run" and run_disabled:
            st, act = "disabled", "none (greyed): error sfx (RUN vs bosses and scripted fights, C4, Pass 11 §6; RUN% 0 backstop)"
        out.append((tid, lab, act, st, ""))
    return out


DUNERATS = [("DUNERAT A", ENEMY_SLOTS[0]), ("DUNERAT B", ENEMY_SLOTS[1])]


def device_sheet(dev_id):
    d = DEVICES[dev_id]
    ps = []
    if d.platform == "pc":
        ps.append(build_panel(Panel("A", "A  Windows 1080p default: keyboard/gamepad, NO touch column (Pass 11 §6)", d,
                                    island="none", touch_ui=False, enemies=DUNERATS), []))
        ps.append(build_panel(Panel("B", "B  Touchscreen PC: column capped at 240 DIP (LOCKED). Show-after-first-touch = PROPOSAL", d,
                                    island="none", enemies=DUNERATS), cmd_rows()))
        ps.append(build_panel(Panel("C", "C  Touchscreen PC, target select: both surfaces work (Pass 11 §6); 240 DIP cap LOCKED", d,
                                    island="none", mode="target", enemies=DUNERATS,
                                    crumb=["FIGHT ▸ choose target"]),
                              [("tgt_row_0", "DUNERAT A", "tap highlighted = CONFIRM", "highlighted", ""),
                               ("tgt_row_1", "DUNERAT B", "tap = move cursor", "enabled", ""), None, None, None],
                              enemy_targets=True))
        return ps
    ps.append(build_panel(Panel("A", f"A  Command select, cutout LEFT (UIInterfaceOrientation.landscapeRight), right-hand column", d,
                                island="left", enemies=DUNERATS), cmd_rows()))
    ps.append(build_panel(Panel("B", f"B  Command select, cutout RIGHT (UIInterfaceOrientation.landscapeLeft), right-hand column", d,
                                island="right", enemies=DUNERATS), cmd_rows()))
    ps.append(build_panel(Panel("C", "C  Left-hand column option (Pass 11 §6), cutout LEFT", d, island="left", hand="left",
                                enemies=DUNERATS), cmd_rows()))
    ps.append(build_panel(Panel("D", "D  Left-hand column option, cutout RIGHT", d, island="right", hand="left",
                                enemies=DUNERATS), cmd_rows()))
    if dev_id == "iphone15":
        ps.append(build_panel(Panel("E", "E  R1 FALLBACK (top inset 20 pt reported): footer row moves to the opposite side bar", d,
                                    island="left", fallback=True, enemies=DUNERATS), cmd_rows()))
        ps.append(build_panel(Panel("F", "F  R1 FALLBACK, left-hand column: footer in the right bar", d,
                                    island="right", hand="left", fallback=True, enemies=DUNERATS), cmd_rows()))
    return ps


def screens():
    d = DEVICES["iphone15"]
    out = {}
    # SPELL list ({HERO} = Edric, Lv 1 spells, Pass 6 §1). C2 format; 2/2 = Edric's Lv 1 pool at the Warden (Pass 12 §5).
    spell = [("spl_stone", "STONE", "1 foe, earth; cursor/CONFIRM -> enemy target", "highlighted", spell_text("STONE", 2, 2)),
             ("spl_brace", "BRACE", "self Def +30% (3 rds); CONFIRM casts, no target step", "enabled", spell_text("BRACE", 2, 2)),
             None, None, None]
    out["battle-spell"] = [
        build_panel(Panel("A", "A  SPELL list ({HERO}, Lv 1: STONE / BRACE, Pass 6 §1). C2 rows `STONE    2/2`; PAGE_L/R greyed", d,
                          mode="list", enemies=DUNERATS, crumb=["SPELL ▸ pick a spell"]), spell),
        build_panel(Panel("B", "B  STONE ▸ enemy target (1 foe). DUNERAT A pre-highlighted: 1 tap confirms", d,
                          mode="target", enemies=DUNERATS, crumb=["SPELL ▸ STONE ▸ target"]),
                    [("tgt_row_0", "DUNERAT A", "tap highlighted = CONFIRM", "highlighted", ""),
                     ("tgt_row_1", "DUNERAT B", "tap = move cursor (3rd tap confirms)", "enabled", ""), None, None, None],
                    enemy_targets=True),
    ]
    items1 = [("itm_0", "DRAUGHT", "heals 60 HP, 1 ally -> party target", "highlighted", item_text("DRAUGHT", 2)),
              ("itm_1", "BITTERS", "cures poison, 1 ally -> party target", "enabled", item_text("BITTERS", 1)),
              None, None, None]
    many = ["DRAUGHT", "BITTERS", "EYEWASH", "SALTS", "SMOKEPOT", "BEDROLL", "FIREPOT"]
    counts = [99, 9, 3, 12, 1, 2, 5]      # example counts (bag contents PLACEHOLDER); 99 = stack cap (C2)
    items2 = [(f"itm_{i}", n, "cursor; tap highlighted = CONFIRM", "highlighted" if i == 0 else "enabled", item_text(n, counts[i]))
              for i, n in enumerate(many[:5])]
    items_p2 = [("itm_5", "BEDROLL", "none (greyed): error sfx (field-only in battle, C3, Pass 11 §6)", "disabled", item_text("BEDROLL", counts[5])),
                ("itm_6", "FIREPOT", "80 fire, all foes", "highlighted", item_text("FIREPOT", counts[6])), None, None, None]
    out["battle-item"] = [
        build_panel(Panel("A", "A  ITEM list, Ch 1 bag (Tamar stall: DRAUGHT, BITTERS; Pass 7 §7). C2 rows `DRAUGHT : 2`", d,
                          mode="list", enemies=DUNERATS, crumb=["ITEM ▸ pick an item"]), items1),
        build_panel(Panel("B", "B  ITEM paging 1/2 (names Pass 9 §3; contents PLACEHOLDER; 99 = stack cap). PAGE_R live", d,
                          mode="list", enemies=DUNERATS, crumb=["ITEM ▸ page 1/2"]), items2,
                    foot_state=("disabled", "enabled", "enabled")),
        build_panel(Panel("C", "C  ITEM page 2/2. PAGE_L live, PAGE_R greyed. Field-only BEDROLL greyed (C3)", d,
                          mode="list", enemies=DUNERATS, crumb=["ITEM ▸ page 2/2"]), items_p2,
                    foot_state=("enabled", "disabled", "enabled")),
    ]
    party_rows = lambda hi, all_row: [(f"pty_row_{i}", PARTY_NAMES[i], "tap highlighted = CONFIRM" if i == hi else "tap = move cursor",
                                       "highlighted" if i == hi else "enabled", "") for i in range(4)] + \
        [("pty_all", "ALL", "group spell/item: whole party", "highlighted" if hi == 4 else "enabled", "") if all_row else None]
    out["battle-targeting"] = [
        build_panel(Panel("A", "A  FIGHT ▸ enemy target (ROAD_TUTORIAL, two DUNERATs). Default target = 2 taps total, other = 3 (Pass 11 §6, Q1)", d,
                          mode="target", enemies=DUNERATS, crumb=["FIGHT ▸ choose target"]),
                    [("tgt_row_0", "DUNERAT A", "tap highlighted = CONFIRM", "highlighted", ""),
                     ("tgt_row_1", "DUNERAT B", "tap = move cursor", "enabled", ""), None, None, None], enemy_targets=True),
        build_panel(Panel("B", "B  ITEM DRAUGHT ▸ party target (R3): rows 1–4 = party in order, row 5 empty (single-target)", d,
                          mode="party", enemies=DUNERATS, crumb=["ITEM ▸ DRAUGHT ▸ ally"]),
                    party_rows(0, False), party_targets=4),
        build_panel(Panel("C", "C  Group spell ▸ party target (R3): row 5 = ALL (e.g. RAIN, Pass 6 §1)", d,
                          mode="party", enemies=DUNERATS, crumb=["SPELL ▸ RAIN ▸ ALL"]),
                    party_rows(4, True), party_targets=4),
        build_panel(Panel("D", "D  Ch 1 reality: {HERO} alone (Warden check, Pass 12 §5) → 1 party row", d,
                          mode="party", enemies=DUNERATS, crumb=["ITEM ▸ DRAUGHT ▸ ally"]),
                    party_rows(0, False)[:1] + [None] * 4, party_targets=1),
    ]
    out["battle-targeting"].append(
        build_panel(Panel("E", "E  QC-002 Bell Warden target step: tap target = full 64×64 frame at (48,64), no padding (formation_slots.csv WARDEN_1)", d,
                          mode="target", enemies=[("WARDEN", WARDEN)], crumb=["FIGHT ▸ choose target"]),
                    [("tgt_row_0", "WARDEN", "tap highlighted = CONFIRM", "highlighted", ""), None, None, None, None], enemy_targets=True))
    go = lambda live: [("go_wake", "WAKE AT CHECKPOINT", "tap highlighted = CONFIRM" if live else "inactive until the 4.0 s gate",
                        "highlighted" if live else "inert", ""),
                       ("go_load", "LOAD SAVE", "tap = move highlight" if live else "inactive until the 4.0 s gate",
                        "enabled" if live else "inert", ""), None, None, None]
    out["battle-game-over"] = [
        build_panel(Panel("A", "A  Game over (M41), 0-4.0 s: both rows inactive; all taps ignored (G-02)", d,
                          mode="gameover", gate="before", enemies=[]), go(False)),
        build_panel(Panel("B", "B  Game over after the 4.0 s gate: tap highlighted = CONFIRM, other = move highlight; no tap-anywhere", d,
                          mode="gameover", gate="after", enemies=[]), go(True)),
    ]
    out["battle-run-blocked"] = [
        build_panel(Panel("A", "A  Boss (BELL WARDEN, 64×64): RUN greyed in place (C4, Pass 11 §6; RUN% 0 backstop, Pass 12 §2)", d,
                          mode="command", enemies=[("WARDEN", WARDEN)]), cmd_rows(run_disabled=True)),
        build_panel(Panel("B", "B  Tap on greyed RUN: cursor can land; CONFIRM = error sfx (`sfx_error`); 2-frame shake remains feedback PROPOSAL", d,
                          mode="command", enemies=[("WARDEN", WARDEN)], crumb=["RUN: cursor moves; CONFIRM = error sfx"]),
                    cmd_rows(run_disabled=True)),
    ]
    out["battle-run-blocked"].append(
        build_panel(Panel("C", "C  Mid-fight speech in the message box, no portrait (SL 09:34/09:38): OTTILIE / Hit the silence! (Brad may veto)", d,
                          mode="playback", enemies=[("COLOSSUS (pos PLACEHOLDER)", WARDEN)],
                          msg=("OTTILIE", "Hit the silence!")),
                    [(t, l, "none: action playback (message on screen)", "disabled", sub) for t, l, a, st, sub in cmd_rows(run_disabled=True)]))
    out["battle-modal-box"] = [
        build_panel(Panel("A", "A  Tutorial box up (R4): every tap advances the box and is consumed; column inert", d,
                          mode="modal", round=1, scripted=True, enemies=DUNERATS,
                          box_text=("SYSTEM", False, ["Tap a command. FIGHT", "swings your sword."])), cmd_rows()),
        build_panel(Panel("B", "B  SYSTEM tutorial box, modal 28×3, no portrait (Pass 7 §7). TOBIN's opener moved to the field (grain wagon, SL 09:38)", d,
                          mode="modal", round=1, scripted=True, enemies=DUNERATS,
                          box_text=("SYSTEM", False, ["Tap SPELL, then STONE.", "Earth. Costs 1 charge.", "Inns refill charges."])), cmd_rows()),
        build_panel(Panel("C", "C  Scripted fight 1: RUN greyed in place (C4) + its box (\"RUN won't work here.\" Pass 7 §7)", d,
                          mode="modal", round=1, scripted=True, enemies=DUNERATS,
                          box_text=("SYSTEM", False, ["RUN won't work here.", "Finish the job."])), cmd_rows(run_disabled=True)),
        build_panel(Panel("D", "D  Last box closed: commands enable (FIGHT highlighted). Round 1: REPEAT greyed (A-03)", d,
                          mode="command", round=1, scripted=True, enemies=DUNERATS), cmd_rows(run_disabled=True)),
    ]
    two = [("DUNERAT A", ENEMY_SLOTS[0])]   # DUNERAT B died last round (ROAD_TUTORIAL)
    ed = "tap = select member; tap highlighted = edit this member's command"
    review = [("rv_0", "{HERO}", ed, "enabled", "FIGHT ▸ DUNERAT A"),
              ("rv_1", "NELL", ed, "enabled", "MEND ▸ SEFA"),
              ("rv_2", "SEFA", ed, "enabled", "EMBER ▸ DUNERAT A", "⚠ RETARGET: DUNERAT B gone → default"),
              ("rv_3", "OTTILIE", ed, "enabled", "FIGHT ▸ DUNERAT A", "⚠ FALLBACK: TOLL no charges → FIGHT"),
              None]
    review_ko = [("rv_0", "{HERO}", ed, "enabled", "FIGHT ▸ DUNERAT A"),
                 ("rv_1", "NELL", "none: KO'd, skipped", "disabled", "KO: skipped"),
                 ("rv_2", "SEFA", ed, "enabled", "FIGHT ▸ DUNERAT A", "⚠ FALLBACK: out of FIREPOT → FIGHT"),
                 ("rv_3", "OTTILIE", ed, "enabled", "FROST ▸ DUNERAT A"),
                 None]
    out["battle-repeat-speed"] = [
        build_panel(Panel("A", "A  Round 2+, command entry: REPEAT live (opposite bar, right-hand column). SPEED 1x", d,
                          mode="command", round=2, enemies=DUNERATS), cmd_rows()),
        build_panel(Panel("B", "B  REPEAT REVIEW: queue prefilled per member; fallbacks flagged; REPEAT ✓ = run, BACK = cancel", d,
                          mode="review", round=3, enemies=two, crumb=["REVIEW round: tap REPEAT ✓ to run"]),
                    review, foot_state=("disabled", "disabled", "enabled")),
        build_panel(Panel("C", "C  REVIEW with a KO'd member (skipped) and an item fallback. SPEED 2x", d,
                          mode="review", round=4, speed="2x", enemies=two, crumb=["REVIEW round: tap REPEAT ✓ to run"]),
                    review_ko, foot_state=("disabled", "disabled", "enabled")),
        build_panel(Panel("D", "D  Greyed: round 1 (nothing to repeat). SPEED stays live", d,
                          mode="command", round=1, enemies=DUNERATS), cmd_rows()),
        build_panel(Panel("E", "E  Greyed: party changed last round (KO'd member revived)", d,
                          mode="command", round=5, party_changed=True, enemies=DUNERATS), cmd_rows()),
        build_panel(Panel("F", "F  Left-hand mode: column left, REPEAT/SPEED swap to the right bar. SPEED 4x", d, hand="left",
                          mode="command", round=2, speed="4x", enemies=DUNERATS), cmd_rows()),
        build_panel(Panel("G", "G  R1 fallback, right-hand: REPEAT/SPEED top + PAGE/BACK footer bottom, both in the left bar", d,
                          fallback=True, mode="command", round=2, enemies=DUNERATS), cmd_rows()),
        build_panel(Panel("H", "H  R1 fallback, left-hand: REPEAT/SPEED + footer in the right bar; REVIEW state", d,
                          fallback=True, hand="left", island="right", mode="review", round=3, enemies=two,
                          crumb=["REVIEW round"]), review, foot_state=("disabled", "disabled", "enabled")),
    ]
    return out


# Input map (LOCKED: Pass 11 §6 button table + physical mapping P1; decisions log batch-2 rulings, K1/P1/F1).
# PAD_SNES = the Pass 11 §6 table letters, which are SNES *positions* (A right, B bottom, X top, Y left).
# PAD_GODOT = Godot 4 JoyButton indices (positional SDL: A bottom, B right, X left, Y top) for the default
# (Xbox / PlayStation / Deck) layout. Nintendo-layout pads and the Options toggle swap CONFIRM/CANCEL only.
INPUT_MAP = {
    "UP":      {"keys": ["Up", "W"], "pad_snes": "D-pad up", "pad_godot": "JOY_BUTTON_DPAD_UP"},
    "DOWN":    {"keys": ["Down", "S"], "pad_snes": "D-pad down", "pad_godot": "JOY_BUTTON_DPAD_DOWN"},
    "LEFT":    {"keys": ["Left", "A"], "pad_snes": "D-pad left", "pad_godot": "JOY_BUTTON_DPAD_LEFT"},
    "RIGHT":   {"keys": ["Right", "D"], "pad_snes": "D-pad right", "pad_godot": "JOY_BUTTON_DPAD_RIGHT"},
    "CONFIRM": {"keys": ["Enter", "Z"], "pad_snes": "A", "pad_godot": "JOY_BUTTON_A", "nintendo_godot": "JOY_BUTTON_B"},
    "CANCEL":  {"keys": ["Escape", "X"], "pad_snes": "B", "pad_godot": "JOY_BUTTON_B", "nintendo_godot": "JOY_BUTTON_A"},
    "MENU":    {"keys": ["C"], "pad_snes": "X", "pad_godot": "JOY_BUTTON_Y"},
    "PAGE_L":  {"keys": ["Q"], "pad_snes": "L", "pad_godot": "JOY_BUTTON_LEFT_SHOULDER"},
    "PAGE_R":  {"keys": ["E"], "pad_snes": "R", "pad_godot": "JOY_BUTTON_RIGHT_SHOULDER"},
    "PAUSE":   {"keys": ["P", "Escape (field, nothing open)"], "pad_snes": "Start", "pad_godot": "JOY_BUTTON_START"},
    "REPEAT":  {"keys": ["R"], "pad_snes": "Y", "pad_godot": "JOY_BUTTON_X"},
    "SPEED":   {"keys": ["Tab"], "pad_snes": "Select", "pad_godot": "JOY_BUTTON_BACK"},
}
