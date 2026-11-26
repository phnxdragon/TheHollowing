#!/usr/bin/env python3
"""Naming screen: touch-first layout, hit-area spec and sheets (M1-07, QC-012).

Writes docs/ui/spec/naming.md and docs/ui/screens/naming/naming-<device>.svg (+ .png).
Sheets sit in screens/naming/ so check_layout.py's battle glob (layouts/*.svg + screens/*.svg)
does not pick them up. This file runs its own min-size / gap / placement assertions and exits
non-zero if any target is under 44 pt (56 pt for column rows) or closer than 8 pt to another,
on any listed device, hand or R1 fallback.

Imports ui_model.py and gen_sheets.py read-only (device table, safe area, IntegerScaler and
ThumbBarLayout math, SVG helpers). Does not import gen_specs.py (it rewrites battle specs).
Run: python3 docs/ui/tools/gen_naming.py [--no-png] [--check-only]
"""
import hashlib, math, os, subprocess, sys
from xml.sax.saxutils import escape as E
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ui_model as M
import gen_sheets as G

UI = G.UI
BIBLE_PATH = "/workspace/jrpg/game-bible.md"
fm = G.fm
C = G.C
MONO = "DejaVu Sans Mono, monospace"


def bible_stamp():
    data = open(BIBLE_PATH, "rb").read()
    return hashlib.md5(data).hexdigest()[:8], data.count(b"\n")


BIBLE_MD5, BIBLE_LINES = bible_stamp()

# ---------------- content (SL ruling 2026-11-26 12:30 PT, LOCKED) ----------------
PAGES = {1: [chr(c) for c in range(ord("A"), ord("Z") + 1)],
         2: [chr(c) for c in range(ord("a"), ord("z") + 1)] + ["-", "'", "."]}
assert len(PAGES[1]) == 26 and len(PAGES[2]) == 29
HERO_MAX = 5            # HERO_NAME_MAX, Pass 11 §4 (locked)
DEFAULT = "EDRIC"       # HERO_DEFAULT_NAME, Pass 7 §7
PROMPT_BOX = ("SYSTEM", ["Name the sellsword.", "(5 letters)"])        # CH1_NAMING_01, exact
CONFIRM_BOX = ("SYSTEM", ["{HERO}. Is that right?", "YES / NO"])        # CH1_NAMING_02, exact

# ---------------- geometry (game px; UI/UX, this file) ----------------
TOUCH_DEVICES = ["iphone15", "iphone14", "iphone16pro", "iphone11", "win1080"]
def pt_per_gpx(d, fallback=False):
    s = M.safe_px(d, M.R1_TOP_PT if fallback else None)
    return M.scale_for(s) / d.s
# Smallest pt per game px over every phone layout (incl. R1, where the 16 Pro drops to x4) = 4/3.
MIN_RATIO = min(pt_per_gpx(M.DEVICES[k], fb) for k in TOUCH_DEVICES if M.DEVICES[k].platform == "ios"
                for fb in (False, True))
CELL = math.ceil(M.MIN_PT / MIN_RATIO - 1e-9)     # 33 game px  (44 pt at x4@3x)
GAP = math.ceil(M.GAP_PT / MIN_RATIO - 1e-9)      # 6 game px   (8 pt at x4@3x)
PITCH = CELL + GAP                                 # 39
COLS, ROWS = 6, 5
GRID_W, GRID_H = COLS * CELL + (COLS - 1) * GAP, ROWS * CELL + (ROWS - 1) * GAP   # 228 x 189
GRID_X = (M.BASE[0] - GRID_W) // 2                 # 14
GRID_Y = 31
STRIP_Y, STRIP_H = 3, 24                          # top strip: page tabs, name preview, END (art)
IMG_TAB = {1: (8, STRIP_Y, 28, STRIP_H), 2: (40, STRIP_Y, 28, STRIP_H)}
PREVIEW = (88, STRIP_Y, 80, STRIP_H)
SLOT_X0, SLOT_PITCH, SLOT_GLYPH_Y, SLOT_LINE_Y = 100, 12, 11, 21
IMG_END = (204, STRIP_Y, 44, STRIP_H)
assert GRID_X + GRID_W <= 256 - 8 and GRID_Y + GRID_H <= 224 - 3 and STRIP_Y + STRIP_H < GRID_Y
assert COLS * ROWS >= max(len(v) for v in PAGES.values())


def cell_rect(i):
    """Game-px tap rect of grid cell i (row-major, 6 per row). Same on every device and page."""
    return (GRID_X + (i % COLS) * PITCH, GRID_Y + (i // COLS) * PITCH, CELL, CELL)


def cell_at(p, page):
    """Game px point -> cell index on this page, or -1 (gap, empty cell or outside)."""
    for i in range(len(PAGES[page])):
        x, y, w, h = cell_rect(i)
        if x <= p[0] < x + w and y <= p[1] < y + h:
            return i
    return -1


SL32 = 32   # SL's suggested cell size (12:30 PT): checked below, fails at x4@3x


# ---------------- targets ----------------
class T:
    def __init__(self, id, label, action, kind, px, min_pt, state="enabled", game=None, note=""):
        self.id, self.label, self.action, self.kind, self.px = id, label, action, kind, px
        self.min_pt, self.state, self.game, self.note = min_pt, state, game, note


class P:
    def __init__(self, key, title, dev, hand="right", island="left", fallback=False, page=1, name=DEFAULT,
                 cursor="END", mode="grid", touch_ui=True, notes=()):
        self.key, self.title, self.d = key, title, M.DEVICES[dev]
        self.hand, self.island, self.fallback, self.page, self.name = hand, island, fallback, page, name
        self.cursor, self.mode, self.touch_ui, self.notes = cursor, mode, touch_ui, list(notes)
        d = self.d
        self.safe = M.safe_px(d, M.R1_TOP_PT if fallback else None)
        self.k = M.scale_for(self.safe)
        self.img = M.image_px(self.safe, self.k)
        self.col = M.column(d, self.safe, self.img, hand, fallback) if touch_ui else None
        self.targets = build_targets(self)


def build_targets(p):
    out = []
    g2 = lambda r: M.g2px(p.img, p.k, r)
    pc = p.d.platform == "pc"
    if p.mode == "grid":
        for i, ch in enumerate(PAGES[p.page]):
            hi = p.cursor == i
            act = (f"Q1: tap = move cursor here; tap while highlighted = CONFIRM = type '{ch}'"
                   f" (no-op, no sfx, when the name already has {HERO_MAX})")
            out.append(T(f"cell_p{p.page}_{i:02d}", ch, act, "grid", g2(cell_rect(i)), M.MIN_PT,
                         "highlighted" if hi else "enabled", cell_rect(i)))
        if p.touch_ui:
            end_act = ("Q1: tap = move cursor to END; tap while highlighted = CONFIRM = END -> confirm box"
                       + (" (empty name: restore EDRIC first, SL 12:30 PT)" if not p.name else ""))
            out.append(T("col_end", "END", end_act, "primary", p.col["rows"][4], M.ROW_PT,
                         "highlighted" if p.cursor == "END" else "enabled"))
            for (tid, lab, pg), r in zip((("foot_page_l", "ABC", 1), ("foot_page_r", "abc", 2)), p.col["footer"][:2]):
                if p.page == pg:
                    out.append(T(tid, lab, "none: current page (selected tab); silent, cursor unchanged", "primary", r,
                                 M.FOOTER_PT, "selected"))
                else:
                    out.append(T(tid, lab, f"{'PAGE_L' if pg == 1 else 'PAGE_R'}: show page {pg} "
                                 f"({'A–Z' if pg == 1 else 'a–z - . apostrophe'}); one tap", "primary", r, M.FOOTER_PT))
            out.append(T("foot_back", "BACK", "CANCEL: delete the last letter; one tap; empty name: nothing, silent",
                         "primary", p.col["footer"][2], M.FOOTER_PT))
        if pc:   # in-image strip items meet the minimum only at 1 pt = 1 DIP (x4 = 96 DIP tall)
            for pg in (1, 2):
                out.append(T(f"img_tab_{pg}", "ABC" if pg == 1 else "abc", f"same as foot_page_{'l' if pg == 1 else 'r'} (secondary, PC only)",
                             "secondary", g2(IMG_TAB[pg]), M.MIN_PT, "selected" if p.page == pg else "enabled", IMG_TAB[pg]))
            out.append(T("img_end", "END", "same as col_end (secondary, PC only; Q1)", "secondary", g2(IMG_END), M.MIN_PT,
                         "highlighted" if p.cursor == "END" else "enabled", IMG_END))
    elif p.mode == "prompt":
        out.append(T("advance_any", "TAP ANYWHERE", "CONFIRM: close the prompt box (R4 modal, tap consumed) -> grid",
                     "advance", p.safe, 0))
    elif p.mode == "confirm" and p.touch_ui:
        yes_hi = p.cursor != "NO"
        out.append(T("col_yes", "YES", "Q1: highlighted by default; tap = CONFIRM = accept name -> road", "primary",
                     p.col["rows"][0], M.ROW_PT, "highlighted" if yes_hi else "enabled"))
        out.append(T("col_no", "NO", "Q1: tap = move highlight; tap again = back to grid (name kept, cursor on END)",
                     "primary", p.col["rows"][1], M.ROW_PT, "enabled" if yes_hi else "highlighted"))
        for (tid, lab), r in zip((("foot_page_l", "ABC"), ("foot_page_r", "abc")), p.col["footer"][:2]):
            out.append(T(tid, lab, "none (greyed): sfx_error", "primary", r, M.FOOTER_PT, "disabled"))
        out.append(T("foot_back", "BACK", "CANCEL: same as NO", "primary", p.col["footer"][2], M.FOOTER_PT))
    return out


# ---------------- assertions ----------------
FAILS = []
def check(cond, msg):
    if not cond: FAILS.append(msg)


def sep(a, b):
    dx = max(b[0] - (a[0] + a[2]), a[0] - (b[0] + b[2]), 0)
    dy = max(b[1] - (a[1] + a[3]), a[1] - (b[1] + b[3]), 0)
    return max(dx, dy) if (dx == 0 or dy == 0) else math.hypot(dx, dy)


def inside(a, b): return a[0] >= b[0] and a[1] >= b[1] and a[0] + a[2] <= b[0] + b[2] and a[1] + a[3] <= b[1] + b[3]
def inter(a, b): return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


def assert_panel(p):
    S = p.d.s; tag = f"{p.d.id}/{p.hand}/{'R1' if p.fallback else 'norm'}/{p.mode}/p{p.page}"
    ts = [t for t in p.targets if t.kind != "advance"]
    for t in ts:
        w, h = t.px[2] / S, t.px[3] / S
        check(w >= t.min_pt - 1e-6 and h >= t.min_pt - 1e-6, f"{tag} {t.id} {fm(w)}x{fm(h)} pt < {t.min_pt}")
        check(inside(t.px, p.safe), f"{tag} {t.id} outside safe area")
        if t.kind == "primary":
            check(not inter(t.px, p.img), f"{tag} {t.id} over the game image")
        else:
            check(inside(t.px, p.img), f"{tag} {t.id} in-image target leaves the image")
    for a in range(len(ts)):
        for b in range(a + 1, len(ts)):
            g = sep(ts[a].px, ts[b].px) / S
            check(g >= M.GAP_PT - 1e-6, f"{tag} {ts[a].id}/{ts[b].id} gap {fm(g)} pt < {M.GAP_PT}")


def all_layouts():
    out = []
    for dev in TOUCH_DEVICES:
        for hand in ("right", "left"):
            for fb in (False, True):
                for page in (1, 2):
                    out.append(P("x", "", dev, hand=hand, fallback=fb, page=page, cursor=0))
                out.append(P("x", "", dev, hand=hand, fallback=fb, mode="confirm"))
    return out


# ---------------- panels ----------------
def lead_panels():
    d = "iphone15"
    return [
        P("P", "P  Prompt box (CH1_NAMING_01) over the inert grid: tap anywhere = CONFIRM (R4)", d, mode="prompt",
          notes=["Box: SYSTEM, no portrait, bottom 28x3 (8,160,240,56).",
                 "Grid and column inert while the box is up.", "Tap is consumed; never types a letter."]),
        P("A", "A  Default: EDRIC pre-filled, cursor on END (SL 12:30 PT). Cutout LEFT, right-hand column", d,
          notes=["1 tap on END (already highlighted) = END -> confirm box.", "Accept default = 2 taps total (END, YES).",
                 "Grid cells 33x33 game px = 44x44 pt, 8 pt gaps.", "Column: row 5 END; footer ABC / abc / BACK.",
                 "Rows 1-4 empty: no hit area."]),
        P("B", "B  Mid-edit: 'ED' typed, cursor moved to R (1st tap), next tap types R", d, name="ED", cursor=17,
          notes=["Q1: 1st tap on R = move cursor; 2nd tap = type R.", "Caret = next empty slot (slot 3).",
                 "BACK deletes only via its own target (or CANCEL)."]),
        P("C", "C  Page 2 (a-z - ' .): 'Ed' typed, cursor on r; 29 cells, cell 30 empty", d, name="Ed", page=2, cursor=17,
          notes=["Footer abc = selected (current page): tap is silent.", "ABC returns to page 1, cursor keeps row/col.",
                 "Case is kept as typed (SL 12:30 PT)."]),
        P("D", "D  Empty name: END stays enabled; END restores EDRIC, then the confirm box", d, name="", cursor="END",
          notes=["SL 12:30 PT: END on an empty name restores EDRIC.", "No greyed state on END (supersedes earlier proposal).",
                 "BACK on an empty name: nothing, silent (PROPOSAL)."]),
        P("E", "E  Confirm box (CH1_NAMING_02): YES row 1 (highlighted), NO row 2; no tap-anywhere", d, mode="confirm",
          notes=["Choice box: like G-02 game over, taps off the rows do nothing.", "YES = 1 tap (default highlight).",
                 "NO / BACK / CANCEL -> grid, name kept, cursor on END.", "PAGE greyed: sfx_error."]),
        P("F", "F  Left-hand column option, cutout RIGHT, page 1 mid-edit", d, hand="left", island="right", name="EDR", cursor=8,
          notes=["Column mirrors to the left bar (Pass 11 §6).", "Grid and strip unchanged (art does not change)."]),
        P("G", "G  R1 fallback (top inset 20 pt): footer moves to the opposite bar, bottom-aligned with row 5", d,
          fallback=True, name="ED", cursor="END",
          notes=["Image stays x4; grid cells stay 44 pt.", "BACK and page tabs are in the left bar in this case."]),
    ]


def device_panels(dev):
    d = M.DEVICES[dev]
    if d.platform == "pc":
        return [P("A", "A  Windows 1080p default: keyboard/gamepad, no touch column; in-image strip shows tabs and END", dev,
                  island="none", touch_ui=False, notes=["Cursor drives everything; mouse not required."]),
                P("B", "B  Touchscreen PC: column capped at 240 DIP; in-image cells and strip are also targets", dev,
                  island="none", name="ED", cursor=17, notes=["Cells 132x132 DIP; strip items 96 DIP tall."])]
    return [P("A", f"A  Default EDRIC, cursor on END, right-hand column (x{M.scale_for(M.safe_px(d))})", dev),
            P("B", "B  Page 2 mid-edit, left-hand column", dev, hand="left", island="right", page=2, name="Ed", cursor=17),
            P("C", "C  Confirm box", dev, mode="confirm")]


# ---------------- drawing ----------------
STATE_FILL = {"enabled": C["prim"], "highlighted": C["hi"], "disabled": C["dis"], "selected": "#1d3f86"}


def draw_panel(D, p, sheet, ox, oy, disp_w=852):
    d = p.d; S = d.s; W, H = d.pt
    f = disp_w / W; u = 1 / f
    PT = lambda r: tuple(v / S for v in r)
    GP = lambda r: PT(M.g2px(p.img, p.k, r))
    L, R, Tp, B = d.insets; Tp = M.R1_TOP_PT if p.fallback else Tp
    D.text(ox, oy - 14, p.title, 12.5, C["note"], weight="bold")
    D.add(f'<g id="{sheet}-{p.key}" data-panel="{p.key}" data-screen="naming" data-device="{d.id}" '
          f'data-k="{p.k}" data-hand="{p.hand}" data-fallback="{int(p.fallback)}" data-mode="{p.mode}" '
          f'data-page="{p.page}" data-name="{E(p.name)}" transform="translate({ox},{oy}) scale({fm(f)})">')
    if d.platform == "pc":
        D.rect((-14 * u, -14 * u, W + 28 * u, H + 28 * u), "#26262b", rx=8 * u)
        D.rect((0, 0, W, H), C["screen"])
    else:
        D.rect((-12, -12, W + 24, H + 24), C["bezel"], rx=66)
        D.rect((0, 0, W, H), C["screen"], rx=55 if d.cutout == "island" else 40)
    for r in ((0, 0, L, H), (W - R, 0, R, H), (L, 0, W - L - R, Tp), (L, H - B, W - L - R, B)):
        if r[2] > 0 and r[3] > 0:
            D.add(f'<rect x="{fm(r[0])}" y="{fm(r[1])}" width="{fm(r[2])}" height="{fm(r[3])}" fill="url(#hatch)"/>')
    D.rect(PT(p.safe), C["letter"], C["safe"], 1.5 * u, extra='stroke-dasharray="5 3"')
    if d.cutout != "none":
        cw, ch = (37.33, 126) if d.cutout == "island" else (30, 209)
        cx = (11 if p.island == "left" else W - 11 - cw) if d.cutout == "island" else (0 if p.island == "left" else W - cw)
        D.rect((cx, H / 2 - ch / 2, cw, ch), "#000", "#555", 1, rx=14)
        D.text(L / 2, 40, f"INSET {L} pt", 7, "#fff", "middle", "bold")
        D.text(W - R / 2, 40, f"INSET {R} pt", 7, "#fff", "middle", "bold")
        D.text(L + 4, H - 3, f"bottom inset {B} pt · top inset {Tp} pt" + (" (R1 fallback)" if p.fallback else ""), 6.5, "#fff")
    ix, iy, iw, ih = PT(p.img)
    D.rect((ix, iy, iw, ih), "#1a1d33", "#fff", 0.75 * u, extra=f'data-region="image" data-px="{G.csv(p.img)}"')
    D.text(ix + 3 * u, iy + ih - 3 * u, f"256×224 ×{p.k} · 1 game px = {fm(p.k / S)} pt", 6 * u, "#ccc")
    gsz = lambda n: n * p.k / S   # game px -> pt
    # strip: tabs, preview, END (art; PC secondary targets)
    for pg in (1, 2):
        r = GP(IMG_TAB[pg]); cur = p.page == pg
        D.rect(r, "#2c3355" if cur else "none", "#8890b0", 0.6)
        D.text(r[0] + r[2] / 2, r[1] + r[3] / 2 + gsz(3), "ABC" if pg == 1 else "abc", gsz(8.5), "#fff" if cur else "#7a809a",
               "middle", font=MONO)
    r = GP(PREVIEW); D.rect(r, "#0b0d18", "#fff", 0.8)
    for i in range(HERO_MAX):
        x = SLOT_X0 + i * SLOT_PITCH
        ch = p.name[i] if i < len(p.name) else ""
        caret = i == len(p.name) and p.mode == "grid"
        lr = GP((x, SLOT_LINE_Y, 8, 1))
        D.rect(lr, C["hi"] if caret else "#888")
        if ch:
            gr = GP((x, SLOT_GLYPH_Y, 8, 8))
            D.text(gr[0] + gr[2] / 2, gr[1] + gr[3] - gsz(0.5), ch, gsz(10), "#fff", "middle", font=MONO)
    r = GP(IMG_END); end_hi = p.cursor == "END" and p.mode == "grid"
    D.rect(r, "#3a3010" if end_hi else "none", C["hi"] if end_hi else "#8890b0", 0.8 if end_hi else 0.6)
    D.text(r[0] + r[2] / 2, r[1] + r[3] / 2 + gsz(3), "END", gsz(8.5), C["hi"] if end_hi else "#fff", "middle", font=MONO)
    # grid (drawn in every mode; inert under boxes)
    glyphs = PAGES[p.page]
    for i in range(COLS * ROWS):
        r = GP(cell_rect(i))
        if i >= len(glyphs):
            D.rect(r, "none", "#3a3f55", 0.5, extra='stroke-dasharray="2 2"'); continue
        hi = p.cursor == i and p.mode == "grid"
        D.rect(r, "#3a3010" if hi else "#262b40", C["hi"] if hi else "#59607d", 1.4 if hi else 0.6)
        D.text(r[0] + r[2] / 2, r[1] + r[3] / 2 + gsz(3.2), glyphs[i], gsz(10), C["hi"] if hi else "#fff", "middle", font=MONO)
    c0 = GP(cell_rect(0))
    D.text(ix - 4, c0[1] + 10, f"cell {fm(c0[2])}×{fm(c0[3])} pt", 7, C["dim"], "end")
    D.text(ix - 4, c0[1] + 19, f"gap {fm(gsz(GAP))} pt", 7, C["dim"], "end")
    if p.mode in ("prompt", "confirm"):
        br = GP(M.BOX); D.rect(br, "#10131f", "#fff", 1.2)
        lines = PROMPT_BOX[1] if p.mode == "prompt" else [CONFIRM_BOX[1][0].replace("{HERO}", p.name or DEFAULT), CONFIRM_BOX[1][1]]
        for j, s in enumerate(lines):
            tr = GP((16, 168 + j * 16, 8, 8))
            D.text(tr[0], tr[1] + tr[3], s, gsz(10), "#fff", font=MONO)
    # targets
    for t in p.targets:
        r = PT(t.px)
        attrs = (f'data-id="{t.id}" data-kind="{t.kind}" data-state="{t.state}" data-px="{G.csv(t.px)}" '
                 f'data-min-pt="{t.min_pt}" data-action="{E(t.action)}"')
        if t.kind == "advance":
            D.rect(r, "none", "#fff", 1.2, extra=f'stroke-dasharray="6 4" {attrs}')
            D.text(r[0] + r[2] / 2, r[1] + 16, "TAP ANYWHERE = CONFIRM (advance box)", 9, "#fff", "middle", "bold")
        elif t.kind == "primary":
            fill = STATE_FILL.get(t.state, C["prim"])
            D.rect(r, fill, "#fff" if t.state == "selected" else "none", 1, rx=5, extra=attrs)
            col = "#111" if t.state == "highlighted" else "#fff"
            D.text(r[0] + r[2] / 2, r[1] + r[3] / 2 + 1, t.label + (" ●" if t.state == "selected" else ""), 11, col, "middle", "bold")
            D.text(r[0] + r[2] / 2, r[1] + r[3] - 4, f"{fm(r[2])}×{fm(r[3])} pt", 6, col, "middle")
        else:
            D.rect(r, "none", C["hi"] if t.state == "highlighted" else C["sec"], 0.5,
                   extra=f'stroke-dasharray="1.5 1.5" {attrs}')
    D.add("</g>")
    # notes column
    ax = ox + disp_w + 24
    lines = list(p.notes) + [f"safe {fm(p.safe[2] / S)}×{fm(p.safe[3] / S)} pt · image ×{p.k} · {d.name}"]
    for i, s in enumerate(lines):
        D.text(ax, oy + 8 + i * 12, s, 8.4, C["note"])


def write_sheet(name, title, header, panels, out_svg, png=True):
    D = G.Doc(); HEAD = 40 + 14 * len(header) + 30
    ph = [max(p.d.pt[1] * 852 / p.d.pt[0] + 75, 230) for p in panels]
    Wd = 1360; Ht = int(HEAD + sum(ph) + 40)
    D.add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{Wd}" height="{Ht}" viewBox="0 0 {Wd} {Ht}" data-units="pt" '
          f'data-sheet="{name}" data-generator="docs/ui/tools/gen_naming.py" data-bible-md5="{BIBLE_MD5}">')
    D.add('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
          f'<rect width="6" height="6" fill="{C["inset"]}" opacity="0.35"/><line x1="0" y1="0" x2="0" y2="6" '
          f'stroke="{C["inset"]}" stroke-width="2.5"/></pattern></defs>')
    D.rect((0, 0, Wd, Ht), "#f3f1ea")
    D.text(30, 32, title, 19, C["note"], weight="bold")
    for i, s in enumerate(header): D.text(30, 54 + i * 14, s, 8.8, C["note"])
    y = HEAD + 26
    for i, p in enumerate(panels):
        draw_panel(D, p, name, 48, y)
        y += ph[i]
    D.add("</svg>")
    os.makedirs(os.path.dirname(out_svg), exist_ok=True)
    open(out_svg, "w").write("\n".join(D.o))
    if png: subprocess.run(["rsvg-convert", "-z", "2", "-o", out_svg[:-4] + ".png", out_svg], check=True)


HEADER = [f"Generated by docs/ui/tools/gen_naming.py · bible md5 {BIBLE_MD5} · spec docs/ui/spec/naming.md · M1-07 / QC-012 · labels ABC / abc / BACK / END = PROPOSAL (SL)",
          "Charset, pages, defaults, 5-letter cap, END-on-empty = SL ruling 2026-11-26 12:30 PT. Geometry = UI/UX. Grid cells are in-image PRIMARY targets because each is ≥ 44 pt on every phone (Pass 11 §6: in-image rows that meet the minimum work).",
          "Legend: red hatch = inset · green dashed = safe area · blue = side-bar target (yellow = highlighted / cursor, dark blue ● = current page, grey = greyed) · grid cell outline = tap rect · dashed white = TAP ANYWHERE."]


# ---------------- spec ----------------
def rect_rows(p):
    S = p.d.s; sx, sy = p.safe[0], p.safe[1]
    out = ["| id | label | action on tap | rect pt (x, y, w×h) | safe-rel pt (x, y) | px (x, y, w×h) | game px | state |",
           "|---|---|---|---|---|---|---|---|"]
    for t in p.targets:
        r = t.px
        out.append(f"| `{t.id}` | {E(t.label)} | {t.action} | {fm(r[0]/S)}, {fm(r[1]/S)}, {fm(r[2]/S)}×{fm(r[3]/S)} | "
                   f"{fm((r[0]-sx)/S)}, {fm((r[1]-sy)/S)} | {r[0]}, {r[1]}, {r[2]}×{r[3]} | "
                   f"{', '.join(map(str, t.game)) if t.game else '—'} | {t.state} |")
    return out


def spec_md(lead, devsheets):
    L = []; a = L.append
    a("# Naming screen: touch-first layout and hit-area spec (M1-07, QC-012)")
    a("")
    a(f"Status: **PROPOSAL for SL/JP review** (layout, flow details, labels). Content is ruled. Bible md5 `{BIBLE_MD5}` ({BIBLE_LINES} lines, live stamp). "
      "Generated by `docs/ui/tools/gen_naming.py`; do not hand-edit. The generator asserts every target ≥ 44 pt (column rows ≥ 56 pt), ≥ 8 pt apart, inside the safe area, and side-bar targets off the image, on every device below, both hands, normal and R1 fallback; it exits 1 on any failure.")
    a("")
    a("Refs by Pass and § (line numbers move): Pass 7 §7 Ch 1 \"1. Title → naming screen\" (CH1_NAMING_01/02 strings, default EDRIC); Pass 11 §2 (safe area, integer scale); Pass 11 §4 (`{HERO}` 5 characters, 28×3 box, 8×8 font); Pass 11 §6 (every menu item tappable, naming finishable by taps alone, Q1 tap counts, R4 modal boxes, CC-01 column, ≥ 44 pt, ≥ 8 dp gaps, in-image targets allowed where they meet the minimum); decisions log 2026-11-26 12:30 PT (naming content), 02:34 PT (M02 naming edge cases), 09:15 PT (G-02 choice-row precedent), 10:56/11:12 PT (greyed controls, `sfx_error`).")
    a("")
    a("Sheets (each + `.png`): `docs/ui/screens/naming/naming-iphone15.svg` (lead, 8 panels), `naming-iphone16pro.svg`, `naming-iphone11.svg`, `naming-iphone14.svg`, `naming-win1080.svg`. They sit in `screens/naming/` so the battle checker's `screens/*.svg` glob skips them.")
    a("")
    a("## Ruled content (SL 2026-11-26 12:30 PT, LOCKED)")
    a("- Page 1: `A`–`Z` (26 cells). Page 2: `a`–`z` plus `-`, `'`, `.` (29 cells). No digits, no space. Case is kept as typed.")
    a("- Page toggle, BACK and END live in the side column; the grid holds letters only.")
    a("- Name pre-filled `EDRIC`, cursor starts on END. Max 5 characters (`HERO_NAME_MAX`). A 6th letter does nothing (no `sfx_error`).")
    a("- END on an empty name restores `EDRIC` and goes to the confirm box. **END is never greyed** (supersedes my earlier greyed-END proposal).")
    a("")
    a("## Why 33 game px cells, not the suggested 32")
    a("Cell size is set by the smallest pt-per-game-px on any phone layout. On the iPhone 15/16 and 14 (×4 @3x), and the 16 Pro under the R1 fallback (drops to ×4), 1 game px = 4/3 pt. 44 pt ÷ 4/3 = **33 game px**; 8 pt gap ÷ 4/3 = **6 game px**.")
    a("")
    a("| Device | scale | pt / game px | 32 px cell | 33 px cell | 6 px gap |")
    a("|---|---|---|---|---|---|")
    for dev in TOUCH_DEVICES:
        d = M.DEVICES[dev]
        for fb in (False, True):
            k = M.scale_for(M.safe_px(d, M.R1_TOP_PT if fb else None)); r = k / d.s
            if fb and k == M.scale_for(M.safe_px(d)): continue
            a(f"| {d.name}{' (R1)' if fb else ''} | ×{k} @{d.s}x | {fm(r)} | {fm(SL32 * r)} pt{' **FAIL**' if SL32 * r < 44 else ''} | {fm(CELL * r)} pt | {fm(GAP * r)} pt |")
    a("")
    a(f"32 px gives 42.67 pt on the lead device, under the 44 pt floor. So: **{COLS} columns × {ROWS} rows, {CELL}×{CELL} cells, {GAP} px gaps, {PITCH} px pitch** = {GRID_W}×{GRID_H} game px. 30 slots hold page 2's 29. A 5-row grid is the only shape that fits: 4 rows would need 8 columns = 306 px > 256.")
    a("")
    a("## Screen layout (game px, all devices, all inputs; art does not change for touch)")
    a("| Element | rect (x, y, w×h) | notes |")
    a("|---|---|---|")
    a(f"| Page tabs (art) | ABC {G.csv(IMG_TAB[1])}; abc {G.csv(IMG_TAB[2])} | current page bright. Phones: art only (24 px = 32 pt < 44). PC: secondary targets (96 DIP) |")
    a(f"| Name preview | {G.csv(PREVIEW)} | 5 slots, glyph x = {SLOT_X0} + 12·i, y {SLOT_GLYPH_Y}; slot underline y {SLOT_LINE_Y} (8×1). Caret = highlighted underline on the next empty slot; none when 5 are typed. Not a target |")
    a(f"| END indicator (art) | {G.csv(IMG_END)} | mirrors the cursor when on END (keyboard/pad need to see it). Phones: art only. PC: secondary target |")
    a(f"| Grid | origin {GRID_X},{GRID_Y}; {GRID_W}×{GRID_H} | cell i: ({GRID_X} + 39·(i mod 6), {GRID_Y} + 39·(i div 6), 33, 33). 8×8 glyph at cell + (12, 12) (PLACEHOLDER art offset) |")
    a("| Prompt / confirm box | 8,160, 240×56 | locked 28×3 bottom box, SYSTEM, no portrait. Covers grid rows 4–5 while up; grid is inert under it |")
    a("")
    a("Page maps (row-major): page 1 rows `ABCDEF` `GHIJKL` `MNOPQR` `STUVWX` `YZ····`; page 2 rows `abcdef` `ghijkl` `mnopqr` `stuvwx` `yz-'.·` (· = empty slot: no target, cursor skips it).")
    a("")
    a("## Side column (CC-01, same rects as battle; PROPOSAL assignment)")
    a("| Slot | Grid state | Confirm-box state |")
    a("|---|---|---|")
    a("| Rows 1–4 | empty, no hit area | row 1 **YES** (default highlight), row 2 **NO**, rows 3–4 empty |")
    a("| Row 5 | **END** (Q1; starts highlighted) | empty |")
    a("| Footer 1 (PAGE_L) | **ABC** → page 1; selected (●) on page 1, tap silent | greyed: `sfx_error` |")
    a("| Footer 2 (PAGE_R) | **abc** → page 2; selected on page 2, tap silent | greyed: `sfx_error` |")
    a("| Footer 3 (Back) | **BACK** = CANCEL = delete last letter; empty: nothing | BACK = NO |")
    a("")
    a("Why this split: footer buttons fire on one tap (as in battle), so BACK and page switching need no second tap. END and YES are commits, so they keep the Q1 two-tap guard, except that END starts highlighted (accept default = 2 taps: END, YES). BACK in the footer keeps the CC-01 meaning of the Back slot. END on row 5 sits just above the footer for thumb reach; the confirm box guards against a slip onto END.")
    a("")
    a("## Flow")
    a("1. New Game → prompt box CH1_NAMING_01 \"Name the sellsword.\" / \"(5 letters)\" over the inert grid (R4: tap anywhere = CONFIRM, consumed). M02 starts here (02:32 PT).")
    a("2. Grid, page 1, name `EDRIC`, cursor on END.")
    a("3. Grid cell tap (Q1): unhighlighted → cursor moves there; highlighted → CONFIRM = append that glyph if fewer than 5 letters, else nothing (silent). The cursor stays on the cell, so a double letter is one more tap.")
    a("4. BACK / CANCEL: delete the last letter. One per tap or press, no hold-repeat (PROPOSAL). Empty name: nothing, silent (PROPOSAL).")
    a("5. Page switch (ABC / abc, PAGE_L / PAGE_R): cursor keeps its row and column; if that slot is empty on the new page it clamps to the page's last glyph (PROPOSAL). If the cursor is on END it stays on END.")
    a("6. END (Q1, or MENU then CONFIRM): empty name → `EDRIC` first (SL ruling). Then confirm box CH1_NAMING_02 \"{HERO}. Is that right?\" / \"YES / NO\" with `{HERO}` = the name.")
    a("7. Confirm box: a choice box, like the G-02 game-over rows: no tap-anywhere; taps off the rows do nothing. YES starts highlighted (PROPOSAL). YES = CONFIRM → store the name as typed → caravan road (D-SL2). NO, BACK or CANCEL → back to the grid with the name kept, cursor on END (PROPOSAL).")
    a("")
    a("Tap counts: accept the default = 2. Type a new 5-letter name from `EDRIC` = 5 BACKs + 2 per letter (1 for a repeated letter) + 2 for END + 1 for YES = 18 for a name like `NELLA`.")
    a("")
    a("## Input parity (naming)")
    a("| Action | Touch | Keyboard (default) | Gamepad (SNES position) | Abstract action |")
    a("|---|---|---|---|---|")
    a("| Move cursor | tap an unhighlighted cell / END | arrows, WASD | D-pad | UP/DOWN/LEFT/RIGHT |")
    a("| Type highlighted glyph | tap the highlighted cell | Enter, Z | A | CONFIRM |")
    a("| Delete last letter | footer BACK (one tap) | Escape, X | B | CANCEL |")
    a("| Jump to END | tap END (moves cursor) | C | X | MENU |")
    a("| Fire END | tap highlighted END | MENU then Enter/Z | X then A | MENU + CONFIRM |")
    a("| Page 1 (A–Z) | footer ABC | Q | L | PAGE_L |")
    a("| Page 2 (a–z - ' .) | footer abc | E | R | PAGE_R |")
    a("| Close prompt box | tap anywhere | Enter/Z | A | CONFIRM |")
    a("| YES / NO | tap row (Q1) | arrows + Enter/Z; Escape/X = NO | D-pad + A; B = NO | UP/DOWN, CONFIRM, CANCEL |")
    a("| Unused here | — | R, Tab, P | Y, Select, Start | REPEAT, SPEED, PAUSE (no effect on naming; PAUSE: see open questions) |")
    a("")
    a("Cursor space (keys/pad, PROPOSAL): the 6×5 grid plus END. LEFT/RIGHT wrap within a row; RIGHT off column 6 goes to END, LEFT/RIGHT from END return to column 6 / column 1 of the row the cursor came from. UP/DOWN wrap within the column and skip empty slots. Q (PAGE_L) on page 1 and E (PAGE_R) on page 2 do nothing (silent), matching the selected-tab tap.")
    a("")
    a("## Per-device geometry (for the Code Lead)")
    a("Grid rects in game px are identical everywhere (above). Device px = image origin + game px × k. pt = px ÷ scale. Column rects are the existing ThumbBarLayout CC-01 rects (`src/display/`), right- or left-hand, R1 fallback included; nothing new to compute.")
    a("")
    a("| Device | safe area px (x, y, w×h) | ×k | image origin px | cell px | cell pt | gap pt | cell 0 px | cell 29 px | END (row 5) pt | footer ABC / abc / BACK pt (w×h each) |")
    a("|---|---|---|---|---|---|---|---|---|---|---|")
    for dev in TOUCH_DEVICES:
        for fb in ((False,) if M.DEVICES[dev].platform == "pc" else (False, True)):
            p = P("x", "", dev, fallback=fb, cursor=0)
            d = p.d; S = d.s
            c0 = M.g2px(p.img, p.k, cell_rect(0)); c29 = M.g2px(p.img, p.k, cell_rect(29))
            e = p.col["rows"][4]; ft = p.col["footer"]
            a(f"| {d.name}{' R1' if fb else ''} | {G.csv(p.safe)} | {p.k} | {p.img[0]},{p.img[1]} | {CELL*p.k} | {fm(CELL*p.k/S)} | {fm(GAP*p.k/S)} | "
              f"{G.csv(c0)} | {G.csv(c29)} | {fm(e[0]/S)},{fm(e[1]/S)} {fm(e[2]/S)}×{fm(e[3]/S)} | "
              f"{' / '.join(f'{fm(r[0]/S)},{fm(r[1]/S)}' for r in ft)} ({fm(ft[0][2]/S)}×{fm(ft[0][3]/S)}) |")
    a("")
    a("Right-hand column shown; left-hand mirrors via ThumbBarLayout. On Windows 1080p the column appears only on a touchscreen PC (240 DIP cap, LOCKED); keyboard/gamepad default has no column, and the in-image tabs and END indicator are secondary targets there.")
    a("")
    a("### Code Lead: replace the dev grid")
    a("```gdscript")
    a("# naming_view.gd (geometry only; content from SL 12:30 PT)")
    a(f"const COLS := {COLS}")
    a(f"const ORIGIN := Vector2i({GRID_X}, {GRID_Y})")
    a(f"const CELL := Vector2i({CELL}, {CELL})")
    a(f"const PITCH := Vector2i({PITCH}, {PITCH})   # {CELL} + {GAP} gap")
    a("static func cell_rect(i: int) -> Rect2i:")
    a("\treturn Rect2i(ORIGIN + Vector2i((i % COLS) * PITCH.x, (i / COLS) * PITCH.y), CELL)")
    a("static func cell_at(p: Vector2i, count: int) -> int:   # count = glyphs on the current page (26 or 29)")
    a("\tfor i in count:")
    a("\t\tif cell_rect(i).has_point(p): return i")
    a("\treturn -1   # gaps and empty slots are dead: no action")
    a("```")
    a("- Remove BACK/END from `cells` and from the grid; they are side-column targets: END = ThumbBarLayout row 5; BACK/ABC/abc = the footer's Back/PAGE_L/PAGE_R rects. In-image END and tabs are drawn at the strip rects above (art; PC-only secondary targets).")
    a("- Routing (matches the CL's QC-012 fix): touch in naming is **not** TEXT mode. A tap converts device px → game px with the IntegerScaler, then `NamingModel.tap(cell_at(p, page_len))` (Q1). Column taps: END → `tap(END)` (Q1); footer BACK → `cancel()` once; ABC/abc → `set_page(1/2)`; nothing injects CONFIRM or CANCEL. Taps in gaps, empty slots, the strip (phones) or letterbox do nothing.")
    a("- Prompt and confirm boxes: prompt = R4 tap-anywhere CONFIRM (consumed). Confirm = choice box: only YES/NO rows (and BACK = NO) take taps.")
    a("- Model changes implied by the ruling: two glyph pages; END on empty → name = HERO_DEFAULT_NAME then confirm (replace the `empty can't be confirmed` assumption); 6th letter silent no-op; `strip_edges` no longer needed (no space glyph).")
    a("- Touch hit test uses the full 33×33 rect only (no padding): adjacent rects are exactly 8 pt apart at ×4@3x, so any padding would break the 8 dp rule.")
    a("")
    a("## Lead device sheet (iPhone 15/16, ×4) target tables")
    for p in lead:
        a(f"### {p.title}")
        a("")
        L.extend(rect_rows(p))
        a("")
    a("## Other device sheets")
    for dev, ps in devsheets:
        d = M.DEVICES[dev]
        p = ps[1] if d.platform == "pc" else ps[0]
        a(f"### {d.name}: {p.title}")
        a("")
        L.extend(rect_rows(p))
        a("")
    a("## PROPOSALS for the SL (not in the bible)")
    a("- **Labels:** page tabs `ABC` / `abc`, `BACK`, `END` (3–4 chars, 8×8 font). Alternatives: `A-Z` / `a-z`; `DEL` for BACK. Confirm-box YES/NO rows reuse the string's words.")
    a("- Column assignment (END row 5; footer ABC / abc / BACK; rows 1–4 empty) and confirm-box rows (YES row 1, NO row 2).")
    a("- Current-page tab tap is silent (not `sfx_error`): it's a selected state, not a greyed control.")
    a("- BACK on an empty name: silent no-op. No hold-to-repeat delete.")
    a("- Page switch keeps row/column, clamping to the last glyph; cursor space and wrap rules above.")
    a("- Confirm box: YES default; NO/BACK/CANCEL return to the grid with the name kept and the cursor on END.")
    a("- Strip layout (tabs, preview slots, caret, END indicator) and the glyph offset in cells are PLACEHOLDER art positions for Pixel Art.")
    a("")
    a("## Open questions")
    a("- **SL: back-out to the title.** The 02:34 PT entry rules the music for backing out of naming, but no control is specified. Recommendation: no back-out in M1 on any input (BACK on empty does nothing), so a held or repeated BACK can never dump the player to the title. If one is wanted, put `TITLE` on column row 1 with the Q1 two-tap guard, plus PAUSE on keys/pad.")
    a("- **SL: 32 → 33 px cells** (geometry note, not content): 32 fails 44 pt on the lead device; 33 is used.")
    a("")
    a("## On-device checks (Brad / QC, TestFlight)")
    a("- Mis-tap rate between adjacent cells at ×4 (exactly 44 pt cells, 8 pt gaps): target < 2 misses per 100 taps; type `EDRIC`, `Nell'`, `a-b.c`. Corner cells next to the bezel (A, F, Y, row 5) included.")
    a("- Taps landing in the 8 pt gaps do nothing: is that felt as a dead tap? (If so, report; padding is not allowed by the gap rule.)")
    a("- Thumb reach of END (row 5) and BACK (footer, far right) one-handed, both hands, both orientations; and BACK in the opposite bar under R1.")
    a("- Slip from BACK onto END when END is highlighted: the confirm box must catch it (NO returns with the name intact).")
    a("- Glyph legibility: 8×8 glyphs at 10.67 pt (×4 @3x) and 12 pt (×3 @2x, iPhone 11); `l`/`I`, `'`/`.`, `-` distinguishable on the real font.")
    a("- Name preview: case visible, caret readable; the 5th letter leaves no caret.")
    a("- 6th-letter tap is silent and doesn't feel broken (SL ruled no `sfx_error`).")
    a("")
    open(os.path.join(UI, "spec", "naming.md"), "w").write("\n".join(L) + "\n")


def main():
    png = "--no-png" not in sys.argv
    for p in all_layouts() + lead_panels() + [q for dev in ("iphone16pro", "iphone11", "iphone14", "win1080") for q in device_panels(dev)]:
        assert_panel(p)
    # 32 px cross-check: confirm the SL's suggestion really fails at x4@3x (keeps the reasoning honest)
    assert SL32 * MIN_RATIO < M.MIN_PT <= CELL * MIN_RATIO
    if FAILS:
        print("FAIL:\n  " + "\n  ".join(FAILS)); sys.exit(1)
    n = len(all_layouts())
    print(f"gen_naming: min-size/gap/placement OK on {n} layouts (5 devices x 2 hands x normal/R1 x page1/page2/confirm); "
          f"cell {CELL} px, gap {GAP} px, min ratio {fm(MIN_RATIO)} pt/px; bible {BIBLE_MD5}")
    if "--check-only" in sys.argv: return
    lead = lead_panels()
    devsheets = [(dev, device_panels(dev)) for dev in ("iphone16pro", "iphone11", "iphone14", "win1080")]
    out = os.path.join(UI, "screens", "naming")
    write_sheet("naming-iphone15", "The Hollowing · Naming (touch) · iPhone 15/16 lead, ×4", HEADER, lead,
                os.path.join(out, "naming-iphone15.svg"), png)
    for dev, ps in devsheets:
        write_sheet(f"naming-{dev}", f"The Hollowing · Naming · {M.DEVICES[dev].name}", HEADER, ps,
                    os.path.join(out, f"naming-{dev}.svg"), png)
    spec_md(lead, devsheets)
    print("wrote docs/ui/spec/naming.md and docs/ui/screens/naming/naming-{iphone15,iphone16pro,iphone11,iphone14,win1080}.svg/.png")


if __name__ == "__main__":
    main()
