#!/usr/bin/env python3
"""Tamar stall buy-menu wireframe + hit-area spec (M1-07 / M1-13, SG-07).

Writes docs/ui/spec/shop.md and docs/ui/screens/shop/shop-buy.svg (+ .png).
The sheet lives in a shop/ subfolder so the battle-oriented check_layout.py
glob (layouts/*.svg + screens/*.svg) does not pick it up.

Do not import gen_specs.py: it rewrites battle specs on import.
Imports ui_model.py and gen_sheets.py read-only.
"""
import hashlib, os, subprocess, sys
from xml.sax.saxutils import escape as E
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ui_model as M
import gen_sheets as G

UI = G.UI
BIBLE_PATH = "/workspace/jrpg/game-bible.md"
# Exact locked strings (Pass 7 §7 Tamar stall; SG-07 11:16 PT; pack-full 12:08 PT).
# Do not invent copy.
INTRO = ("STALL KEEPER", False, ["DRAUGHTS and BITTERS.", "Pilgrims bought the rest."])
OK_BOX = ("STALL KEEPER", False, ["Good. Road's long."])
NO_G = ("STALL KEEPER", False, ["Geld first, sellsword."])
FULL = ("STALL KEEPER", False, ["Your pack's full."])  # string id CH1_STALL_05
BYE = ("STALL KEEPER", False, ["Back before dusk.", "I close at the bell."])
PRICE = {"DRAUGHT": 25, "BITTERS": 20}
ROW_CHARS = 13  # ruled format e.g. DRAUGHT   25G


def bible_stamp():
    data = open(BIBLE_PATH, "rb").read()
    return hashlib.md5(data).hexdigest()[:8], data.count(b"\n")


BIBLE_MD5, BIBLE_LINES = bible_stamp()
fm = G.fm
csv = G.csv
f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")


def shop_text(name, price):
    """Ruled row format (12:08 PT): name padded to 8, then price+G right-aligned in 5.
    Always 13 chars, e.g. DRAUGHT   25G, BITTERS   20G."""
    s = f"{name:<8}{str(price) + 'G':>5}"
    assert len(name) <= 8 and len(s) == ROW_CHARS, repr(s)
    return s


def anchor(p, t):
    if t.kind == "advance":
        return "safe area (whole)"
    if t.id == "hud_geld":
        return f"safe.{'left' if p.hand == 'right' else 'right'} (opposite bar), top-aligned to row 1"
    if p.fallback and t.id.startswith("foot_"):
        return f"safe.{'left' if p.hand == 'right' else 'right'} (R1: opposite bar), bottom-aligned to row 5"
    return f"safe.{p.hand}, centred on safe centre Y"


def table(p):
    S = p.device.s
    sx, sy = p.safe[0], p.safe[1]
    out = ["| id | label | action on tap | rect pt (x, y, w×h) | safe-rel pt (x, y) | px (x, y, w×h) | game px | state | anchor |",
           "|---|---|---|---|---|---|---|---|---|"]
    for t in p.targets:
        r = t.px
        out.append(f"| `{t.id}` | {t.label} | {t.action} | {f(r[0]/S)}, {f(r[1]/S)}, {f(r[2]/S)}×{f(r[3]/S)} | "
                   f"{f((r[0]-sx)/S)}, {f((r[1]-sy)/S)} | {r[0]}, {r[1]}, {r[2]}×{r[3]} | "
                   f"{', '.join(map(str, t.game)) if t.game else '—'} | {t.state} | {anchor(p, t)} |")
    if not p.targets:
        out.append("| — | — | no touch UI | — | — | — | — | — | — |")
    return out


def build_shop(p, geld, have, highlight="shop_draught",
               foot_state=("disabled", "disabled", "enabled")):
    """have: dict name -> owned count (0–9)."""
    safe, k, img = M.layout(p)
    p.safe, p.k, p.img = safe, k, img
    p.lb, p.rb = M.bars(safe, img)
    p.context = "field"
    p.geld, p.have = geld, have
    if not p.touch_ui:
        p.col = None
        return p
    col = M.column(p.device, safe, img, p.hand, p.fallback)
    p.col = col
    S = p.device.s

    def row(tid, name, price=None, leave=False):
        if leave:
            lab, act, txt = ("LEAVE",
                             "CANCEL: leave menu -> farewell box (same as BACK)",
                             "LEAVE")
            st = "highlighted" if highlight == tid else "enabled"
        else:
            lab = name
            txt = shop_text(name, price)
            st = "highlighted" if highlight == tid else "enabled"
            owned = have.get(name, 0)
            if owned >= 9:
                act = ("CONFIRM: box \"Your pack's full.\" (Pass 7 §7, CH1_STALL_05); "
                       "stays in the menu, row stays enabled; silent (no sfx_error)")
            elif geld < price:
                act = ("CONFIRM: box \"Geld first, sellsword.\" (Pass 7 §7, SG-07); "
                       "stays in the menu, row stays enabled; silent (no sfx_error)")
            else:
                act = (f"CONFIRM: buy 1 for {price} G, then box \"Good. Road's long.\" "
                       f"(Pass 7 §7, SG-07); sfx_buy (hook silent until SL QA); back to list")
        t = M.Target(tid, lab, act, "primary", col["rows"][{"shop_draught": 0, "shop_bitters": 1, "shop_leave": 4}[tid]],
                     M.ROW_PT, st, sub=txt, text=txt)
        # F1 scale uses the 13-char worst case (ruled row format), so LEAVE does not jump to a huge n.
        t.font_n = M.font_scale(t.px, S, ROW_CHARS)
        t.glyph_px = M.glyph_origin(t.px, S, t.font_n)
        return t

    p.targets.append(row("shop_draught", "DRAUGHT", PRICE["DRAUGHT"]))
    p.targets.append(row("shop_bitters", "BITTERS", PRICE["BITTERS"]))
    p.targets.append(row("shop_leave", "LEAVE", leave=True))
    for (tid, lab, act), st, r in zip(
            [("foot_page_l", "PAGE_L", "PAGE_L"), ("foot_page_r", "PAGE_R", "PAGE_R"),
             ("foot_back", "BACK", "CANCEL: leave menu -> farewell box (same as LEAVE)")],
            foot_state, col["footer"]):
        if st == "disabled" and tid in ("foot_page_l", "foot_page_r"):
            act = "none (greyed): error sfx (`sfx_error`)"
        p.targets.append(M.Target(tid, lab, act, "primary", r, M.FOOTER_PT, st))

    # GELD HUD is drawn in the opposite bar; not a hit target (ruled 12:08 PT).
    opp = p.lb if p.hand == "right" else p.rb
    ox, ow = M._col_x(opp, S, "left" if p.hand == "right" else "right",
                      M.PC_COL_MAX_PT if p.device.platform == "pc" else None)
    y1 = col["rows"][0][1]
    # Two 8×8 lines at sheet scale ×3, plus 8 pt pad and a 2 pt gap.
    n_hud = 3
    gh = M.FONT_PX * n_hud / S
    hud_h_pt = 8 + 2 * gh + 2 + 8
    p.hud = (ox, y1, ow, hud_h_pt * S)
    p.hud_n = n_hud

    if p.mode == "modal":
        for t in p.targets:
            t.state = "inert"
        p.targets.append(M.Target("advance_any", "TAP ANYWHERE",
                                  "CONFIRM or CANCEL (advance box); CANCEL never skips a hold box; "
                                  "hold = speed text; consumed (R4). Post-buy boxes are modal: "
                                  "a second tap advances the box and cannot buy again (double-buy guard)",
                                  "advance", safe, 0, "enabled"))
    return p


def panels():
    d = M.DEVICES["iphone15"]
    P = lambda key, title, mode, geld, have, hi, box=None, fallback=False, crumb=None: build_shop(
        M.Panel(key, title, d, mode=mode, context="field", fallback=fallback,
                box_text=box, crumb=crumb or []),
        geld, have, highlight=hi)
    return [
        P("A", "A  Intro box after talk (R4, modal). Dismiss opens the buy list",
          "modal", 50, {"DRAUGHT": 0, "BITTERS": 0}, "shop_draught", INTRO,
          crumb=["after talk"]),
        P("B", "B  Buy list. Qty 1 per CONFIRM (M1, ruled). Purse 50 GELD (Pass 9 §1)",
          "list", 50, {"DRAUGHT": 0, "BITTERS": 0}, "shop_draught",
          crumb=["buy list"]),
        P("C", "C  Can't afford: 0 G, CONFIRM on DRAUGHT. Box plays; stays in menu; row stays enabled; silent",
          "modal", 0, {"DRAUGHT": 2, "BITTERS": 0}, "shop_draught", NO_G,
          crumb=["insufficient G"]),
        P("D", "D  Purchase: 25 GELD left, qty 1 bought. Box \"Good. Road's long.\", then back to list",
          "modal", 25, {"DRAUGHT": 1, "BITTERS": 0}, "shop_draught", OK_BOX,
          crumb=["result"]),
        P("E", "E  Pack full: DRAUGHT already 9. Box \"Your pack's full.\" (CH1_STALL_05); stays in menu; silent",
          "modal", 50, {"DRAUGHT": 9, "BITTERS": 0}, "shop_draught", FULL,
          crumb=["pack full"]),
        P("F", "F  LEAVE / BACK: farewell box, then field. After dusk the tile is empty (locked)",
          "modal", 25, {"DRAUGHT": 1, "BITTERS": 0}, "shop_leave", BYE,
          crumb=["farewell"]),
    ]


def r1_panel():
    d = M.DEVICES["iphone15"]
    return build_shop(
        M.Panel("R1", "R1 fallback (top inset 20): footer in the opposite bar, bottom-aligned with row 5",
                d, mode="list", context="field", fallback=True),
        50, {"DRAUGHT": 0, "BITTERS": 0}, highlight="shop_draught")


# ---------------- sheet drawer (field shop; not the battle draw_panel) ----------------
KEEPER = (96, 104, 16, 24)   # 16×24 field sprite, position PLACEHOLDER
STALL = (80, 128, 48, 24)    # stall counter, PLACEHOLDER


def draw_shop_panel(D, p, ox, oy, disp_w=852):
    d = p.device
    S = d.s
    W, H = d.pt
    fl = disp_w / W
    u = 1 / fl
    P = lambda r: tuple(v / S for v in r)
    Gp = lambda r: P(M.g2px(p.img, p.k, r))
    L, R, T, B = d.insets
    T = M.R1_TOP_PT if p.fallback else T
    D.text(ox, oy - 14, p.title, 12.5, G.C["note"], weight="bold")
    box = p.box_text
    D.add(f'<g id="{p.sheet}-{p.key}" data-panel="{p.key}" data-device="{d.id}" data-platform="{d.platform}" '
          f'data-dev-px="{d.px[0]},{d.px[1]}" data-scale-pt="{S}" data-insets="{L},{R},{T},{B}" '
          f'data-fallback="{int(p.fallback)}" data-k="{p.k}" data-hand="{p.hand}" data-mode="{p.mode}" '
          f'data-touch-ui="{int(p.touch_ui)}" data-island="{p.island}" data-context="field" '
          f'data-box-portrait="0" data-box-tag="{E(box[0]) if box else ""}" '
          f'data-box-lines="{E("|".join(box[2])) if box else ""}" '
          f'transform="translate({ox},{oy}) scale({fm(fl)})">')
    D.rect((-12, -12, W + 24, H + 24), G.C["bezel"], rx=66)
    D.rect((0, 0, W, H), G.C["screen"], rx=55, extra='data-region="screen"')
    hatch = 'fill="url(#hatch)"'
    for nm, r in (("inset-left", (0, 0, L, H)), ("inset-right", (W - R, 0, R, H)),
                  ("inset-top", (L, 0, W - L - R, T)), ("inset-bottom", (L, H - B, W - L - R, B))):
        if r[2] > 0 and r[3] > 0:
            D.add(f'<rect data-region="{nm}" x="{fm(r[0])}" y="{fm(r[1])}" width="{fm(r[2])}" height="{fm(r[3])}" {hatch}/>')
    D.rect(P(p.safe), G.C["letter"], G.C["safe"], 1.5 * u,
           extra=f'data-region="safe" data-px="{csv(p.safe)}" stroke-dasharray="5 3"')
    cw, ch, cx = 37.33, 126, (11 if p.island == "left" else W - 11 - 37.33)
    D.rect((cx, H / 2 - ch / 2, cw, ch), "#000", "#555", 1, rx=18)
    D.text(cx + cw / 2, H / 2 + 2, "DYNAMIC ISLAND", 6.5, "#bbb", "middle",
           extra=f'transform="rotate(-90 {fm(cx+cw/2)} {fm(H/2)})"')
    D.rect((W / 2 - 110, H - 9, 220, 5), "#ddd", rx=2.5)
    D.text(W / 2, H - 12, "home indicator (approx.)", 6, "#ddd", "middle")
    for xx, v in ((L / 2, L), (W - R / 2, R)):
        D.text(xx, 40, "INSET", 7, "#fff", "middle", "bold")
        D.text(xx, 50, f"{v} pt", 7, "#fff", "middle")
        D.text(xx, 59, f"{v*S} px", 7, "#fff", "middle")
    D.text(L + 4, H - 3, f"bottom inset {B} pt ({B*S} px) · top inset {T} pt"
           + (" (R1 fallback case)" if p.fallback else ""), 6.5, "#fff")

    ix, iy, iw, ih = P(p.img)
    D.rect((ix, iy, iw, ih), "#5a5344", "#fff", 0.75 * u,
           extra=f'data-region="image" data-px="{csv(p.img)}"')
    D.text(ix + 3 * u, iy + 8 * u,
           f"256×224 ×{p.k} = {p.img[2]}×{p.img[3]} px · Tamar stall, field (PLACEHOLDER scene)",
           6 * u, "#fff")
    # stall + keeper (field 16×24). Positions PLACEHOLDER; no bible tile.
    sx, sy, sw, sh = Gp(STALL)
    D.rect((sx, sy, sw, sh), "#8a5a28", "#c9a06a", 0.6,
           extra=f'data-region="prop-stall" data-game="{csv(STALL)}"')
    D.text(sx + sw / 2, sy + sh / 2 + 2 * u, "STALL", 5 * u, "#fff", "middle")
    kx, ky, kw, kh = Gp(KEEPER)
    D.rect((kx, ky, kw, kh), "#c47a3a", "#f0c090", 0.6,
           extra=f'data-region="sprite-keeper" data-game="{csv(KEEPER)}"')
    D.text(kx + kw / 2, ky + 6 * u, "KEEP", 4.5 * u, "#fff", "middle")
    D.text(ix + 3 * u, iy + 16 * u, "keeper 16×24 + stall: positions PLACEHOLDER", 5.5 * u, "#ddd")

    # Pass 11 §4 28×3 box. No portrait: script tag is [STALL KEEPER · none · white].
    up = box is not None
    for nm, g in (("box", M.BOX), ("prompt", M.PROMPT)):
        x, y, w, h = Gp(g)
        col = "#1c2a6a" if (nm == "box" and up) else {"box": "#2b2b44", "prompt": "#888"}[nm]
        D.add(f'<rect data-region="no-touch-{nm}" data-game="{csv(g)}" data-px="{csv(M.g2px(p.img, p.k, g))}" '
              f'x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" fill="{col}" stroke="{G.C["region"]}" '
              f'stroke-width="{fm(0.6*u)}" stroke-dasharray="2 1.5" opacity="0.95"/>')
    bx, by, bw, bh = Gp(M.BOX)
    if up:
        tag, _por, lines = box
        tx = Gp((16, 160, 96, 8))
        D.text(tx[0] + 1 * u, tx[1] + 6 * u, tag, 6 * u, "#ffe9a8", weight="bold")
        ta = Gp(M.TEXT_AREA)
        for i, ln in enumerate(lines):
            D.text(ta[0], ta[1] + (10 + i * 12 * p.k / 3 * 0.75) * u, ln, 8 * u, "#fff",
                   font="DejaVu Sans Mono, monospace")
        D.text(bx + bw - 4 * u, by - 3 * u,
               "BOX UP: modal (R4) · CONFIRM or CANCEL advances · no portrait · field 28×3",
               6 * u, G.C["hi"], "end", "bold")
    else:
        D.text(bx + 3 * u, by + bh - 4 * u,
               "TEXT BOX 8,160 240×56 (28×3) — NO TOUCH · no portrait (STALL KEEPER · none)",
               5 * u, "#ccc")

    # opposite bar: GELD HUD (non-interactive; ruled 12:08 PT)
    if p.touch_ui and p.col:
        empty = p.lb if p.hand == "right" else p.rb
        ex, ey, ew, eh = P(empty)
        D.text(ex + ew / 2, ey + 12 * u, "OPPOSITE BAR", 8 * u, "#9a9", "middle", "bold")
        hx, hy, hw, hh = P(p.hud)
        D.add(f'<rect data-region="hud-geld" data-px="{csv(p.hud)}" x="{fm(hx)}" y="{fm(hy)}" '
              f'width="{fm(hw)}" height="{fm(hh)}" rx="{fm(6)}" fill="#1c2838" stroke="{G.C["dim"]}" '
              f'stroke-width="{fm(1.2*u)}" stroke-dasharray="4 2"/>')
        n = getattr(p, "hud_n", 3)
        gh = M.FONT_PX * n / S
        pad = 8
        D.add(f'<text x="{fm(hx + pad)}" y="{fm(hy + pad + 0.9 * gh)}" '
              f'font-family="DejaVu Sans Mono, monospace" font-size="{fm(gh)}" fill="#ffe9a8" '
              f'xml:space="preserve">GELD</text>')
        D.add(f'<text x="{fm(hx + hw - pad)}" y="{fm(hy + pad + gh + 2 + 0.9 * gh)}" '
              f'font-family="DejaVu Sans Mono, monospace" font-size="{fm(gh)}" fill="#ffe9a8" '
              f'text-anchor="end" xml:space="preserve">{E(str(p.geld))}</text>')
        D.text(hx + hw / 2, hy + hh + 8 * u,
               f"GELD HUD, 8×8 font ×{n}, no hit area", 5.5 * u, G.C["dim"], "middle")
        if p.fallback:
            D.text(ex + ew / 2, ey + eh - 16 * u, "R1 fallback footer at the bottom of this bar", 6.5 * u, G.C["dim"], "middle")
        if p.crumb:
            D.text(ex + ew / 2, ey + 210 * u, p.crumb[0], 8 * u, G.C["hi"], "middle", "bold")

    for t in p.targets:
        x, y, w, h = P(t.px)
        meta = (f'data-target="{t.id}" data-kind="{t.kind}" data-state="{t.state}" data-min="{t.min_pt}" data-px="{csv(t.px)}"'
                + (f' data-text="{E(t.text)}" data-font-n="{t.font_n}" data-glyph-px="{csv(t.glyph_px)}" '
                   f'data-font-src="{M.FONT_SHEET}" data-font-filter="{M.FONT_FILTER}"' if t.text else ""))
        if t.kind == "advance":
            D.add(f'<rect {meta} x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" fill="{G.C["hi"]}" '
                  f'fill-opacity="0.07" stroke="{G.C["hi"]}" stroke-width="{fm(1.2*u)}" stroke-dasharray="8 4"/>')
            D.text(x + w / 2, y + 26 * u,
                   "TAP ANYWHERE in the safe area = advance box (CONFIRM or CANCEL). Tap is consumed.",
                   8 * u, G.C["hi"], "middle", "bold")
            continue
        fill = G.C["dis"] if t.state in ("disabled", "inert") else G.C["prim"]
        stroke = G.C["hi"] if t.state == "highlighted" else "#cfe0ff"
        op = 0.5 if t.state in ("disabled", "inert") else 1
        D.add(f'<rect {meta} x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" rx="{fm(6)}" '
              f'fill="{fill}" stroke="{stroke}" stroke-width="{fm((3 if t.state == "highlighted" else 1)*u)}" '
              f'opacity="{op}"/>')
        if t.min_pt >= 56 and t.text:
            n = t.font_n
            gh = M.FONT_PX * n / S
            tw = len(t.text) * M.FONT_PX * n / S
            gx, gy = t.glyph_px
            tx0 = x + (gx - t.px[0]) / S
            ty0 = y + (gy - t.px[1]) / S
            D.add(f'<text x="{fm(tx0)}" y="{fm(ty0 + gh*0.9)}" font-family="DejaVu Sans Mono, monospace" '
                  f'font-size="{fm(gh)}" fill="#fff" textLength="{fm(tw)}" lengthAdjust="spacingAndGlyphs" '
                  f'xml:space="preserve">{E(t.text)}</text>')
            D.text(x + w - 4 * u, y + 9 * u, f"{fm(w)}×{fm(h)} pt · 8×8 font ×{n} ({fm(gh)} pt glyph)",
                   5 * u, "#e6eeff", "end")
            tag = {"disabled": "greyed", "inert": "inert: box up", "highlighted": "▶ highlighted"}.get(t.state, "")
            if tag:
                D.text(x + w - 4 * u, y + h - 4 * u, tag, 5.5 * u,
                       G.C["hi"] if t.state == "highlighted" else "#eee", "end")
        else:
            D.text(x + w / 2, y + 14 * u, t.label, 7.5 * u, "#fff", "middle", "bold")
            D.text(x + w / 2, y + 24 * u, f"{fm(w)}×{fm(h)} pt", 5.5 * u, "#e6eeff", "middle")
            extra = " · greyed" if t.state == "disabled" else (" · inert" if t.state == "inert" else "")
            D.text(x + w / 2, y + 32 * u, f"{t.px[2]}×{t.px[3]} px{extra}", 5.5 * u, "#e6eeff", "middle")

    if p.touch_ui and p.col:
        gxm = ix + iw + 4 * u if p.hand == "right" else ix - 4 * u
        D.text(gxm, iy + ih / 2, "8 pt gap to image", 5 * u, G.C["dim"], "middle",
               extra=f'transform="rotate(-90 {fm(gxm)} {fm(iy+ih/2)})" dominant-baseline="middle"')
    D.add("</g>")

    ax = ox + disp_w + 30
    ay = oy + 4
    lines = [("HIT AREAS: rect pt (x, y, w×h) · px", True)]
    for t in p.targets:
        r = P(t.px)
        lines.append((f"{t.id}: {fm(r[0])},{fm(r[1])} {fm(r[2])}×{fm(r[3])} pt · {t.px[2]}×{t.px[3]} px"
                      + (f" [{t.state}]" if t.state != "enabled" else ""), False))
    if p.touch_ui and p.col:
        rows = p.col["rows"]
        ft = p.col["footer"]
        top = rows[0][1] / S
        bot = max(rows[-1][1] + rows[-1][3], ft[0][1] + ft[0][3]) / S
        lines += [("", False), ("COLUMN", True),
                  (f"rows x {fm(rows[0][0]/S)}–{fm((rows[0][0]+rows[0][2])/S)} pt, y {fm(top)}–{fm(bot)} pt", False)]
        if p.fallback:
            lines.append((f"R1: rows 5×56+4×8 = 312 pt; footer in {'left' if p.hand=='right' else 'right'} bar, bottom-aligned", False))
        else:
            lines.append((f"5×56+4×8+8+44 = 364 pt; slack {fm(p.safe[3]/S - 364)} pt", False))
        lines.append((f"GELD HUD opposite bar, {fm(p.hud[2]/S)}×{fm(p.hud[3]/S)} pt, no hit", False))
    for i, (s, b) in enumerate(lines):
        D.text(ax, ay + i * 10.5, s, 7.6 if not b else 8.6, G.C["note"], weight="bold" if b else "normal")


def write_sheet(plist, out_svg, png=True):
    D = G.Doc()
    header = [
        f"Lead device iPhone 15/16 (non-Pro), 852×393 pt, insets 59/59/0/21 pt, ×4. Same CC-01 column as battle. "
        f"Bible md5 {BIBLE_MD5} ({BIBLE_LINES} lines). Stall copy is exact (Pass 7 §7, SG-07, 12:08 PT).",
        G.LEGEND,
        "Lilac dashed = locked 28×3 box (Pass 11 §4), no touch. No portrait: script is [STALL KEEPER · none · white]. "
        "Yellow = highlighted (Q1). Confirm = 2nd tap on the highlighted item.",
        "Row 5 is LEAVE (ruled). Qty = 1 per CONFIRM in M1, no stepper. Unaffordable and full-stack rows stay enabled. "
        "Post-buy boxes are modal (double-buy guard). CANCEL advances an open box, never a hold-box skip.",
    ]
    HEAD = 40 + 14 * len(header) + 30
    ph = [p.device.pt[1] * 852 / p.device.pt[0] + 75 for p in plist]
    ph = [max(h, 230) for h in ph]
    Wd, Ht = 1360, HEAD + sum(ph) + 40
    D.add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{Wd}" height="{Ht}" viewBox="0 0 {Wd} {Ht}" data-units="pt" '
          f'data-sheet="shop-buy" data-generator="docs/ui/tools/gen_shop.py">')
    D.add('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
          f'<rect width="6" height="6" fill="{G.C["inset"]}" opacity="0.35"/><line x1="0" y1="0" x2="0" y2="6" '
          f'stroke="{G.C["inset"]}" stroke-width="2.5"/></pattern></defs>')
    D.rect((0, 0, Wd, Ht), "#f3f1ea")
    D.text(30, 32, "The Hollowing · Tamar stall · Buy menu (SG-07, M1-13)", 19, G.C["note"], weight="bold")
    for i, s in enumerate(header):
        D.text(30, 54 + i * 14, s, 8.8, G.C["note"])
    y = HEAD + 26
    for p, h in zip(plist, ph):
        p.sheet = "shop-buy"
        draw_shop_panel(D, p, 48, y, 852)
        y += h
    D.add("</svg>")
    os.makedirs(os.path.dirname(out_svg), exist_ok=True)
    open(out_svg, "w").write("\n".join(D.o) + "\n")
    if png:
        subprocess.run(["rsvg-convert", "-z", "2", "-o", out_svg[:-4] + ".png", out_svg], check=True)
    return out_svg


def shop_md(plist, r1):
    L = []
    a = L.append
    a("# Tamar stall: buy-menu touch spec (M1-07 / M1-13, iPhone 15/16 lead device)")
    a("")
    a("Status: **ruled** 2026-11-26 12:08 PT (M1-13 stall menu). "
      f"Stamped bible md5 `{BIBLE_MD5}` ({BIBLE_LINES} lines; live stamp, not the 12:08 value `96c44208`). "
      "Generated by `docs/ui/tools/gen_shop.py`. Do not hand-edit. Checked layout math matches the battle CC-01 column; "
      "the battle checker does not cover this sheet yet.")
    a("")
    a(f"Bible md5 {BIBLE_MD5}, {BIBLE_LINES} lines. Refs by Pass and § (no line numbers; they move): "
      "Pass 11 §2 (display, safe area, scale), Pass 11 §4 (28×3 box, speaker tag ≤ 12, no portrait window when the script says none), "
      "Pass 11 §6 (touch-first, Q1, R4 modal boxes, CC-01 column, abstract actions, shops must be tap-only), "
      "Pass 9 §1 (starting purse 50 GELD), Pass 9 §2 (ITEMS 16 kinds × 9), Pass 9 §3 (DRAUGHT 25, BITTERS 20), "
      "Pass 9 §8 (Tamar stall), Pass 7 §7 (stall lines); decisions log SG-07 2026-11-26 11:16 PT, "
      "error SFX 11:12 PT, C2 row format, Q1, R4, "
      "SL stall-menu rulings 2026-11-26 12:08 PT, SL `sfx_buy` 2026-11-26 12:12 PT.")
    a("")
    a("Sheet: `docs/ui/screens/shop/shop-buy.svg` (+ `.png`). The file sits in `screens/shop/` so "
      "`check_layout.py`'s `screens/*.svg` glob does not treat a field shop as a battle sheet.")
    a("")
    a("## Device and image (Pass 11 §2)")
    a("| Item | Value |")
    a("|---|---|")
    a("| Device | 2556×1179 px @3x = 852×393 pt |")
    a("| Insets (landscape, UIKit, iOS 17/18) | L 59 / R 59 / T 0 / B 21 pt, same as the battle lead sheet (R2) |")
    a("| Safe area | 734×372 pt = 2202×1116 px at (177, 0) px |")
    a("| Scale | ×4 = 1024×896 px (341.33×298.67 pt) |")
    a("| Side bars | 589 px = 196.33 pt each; column 188.33 pt wide, flush to the safe edge |")
    a("| Status bar | hidden in-game (R1). Display Zoom unsupported for M1 |")
    a("")
    a("Coordinates: pt from the screen's top-left; **safe-rel** = pt from the safe-area origin. 1 game px = 4 device px = 1.333 pt. "
      "The stall scene inside the image is PLACEHOLDER (no bible tile for the keeper). Field sprite size is 16×24 (Pass 11).")
    a("")
    a("## Flow (SG-07, tap-only, Pass 11 §6; rulings 12:08 PT)")
    a("1. **Talk** to the stall keeper on the Tamar-by-day field (existing field A / CONFIRM). After dusk the tile is empty and has no text (locked).")
    a("2. **Intro box** (modal, R4): `STALL KEEPER` / \"DRAUGHTS and BITTERS.\" / \"Pilgrims bought the rest.\" (Pass 7 §7, exact). "
      "Tap anywhere in the safe area = CONFIRM, tap is consumed, column inert. No portrait (`none` in the script). "
      "CANCEL also advances the box and never skips a hold box (these stall boxes are not hold boxes).")
    a("3. Box closes → **buy list** (panel B). Cursor starts on DRAUGHT.")
    a("4. **Q1:** tap a non-highlighted row = move the cursor; tap the highlighted row = CONFIRM.")
    a("5. **CONFIRM on an affordable item with room in the stack** buys **qty 1** (M1, ruled; no stepper). "
      "GELD drops, owned count rises, `sfx_buy` plays (12:12 PT; hook silent until the sound passes SL QA), "
      "then the result box plays: \"Good. Road's long.\" (exact). Dismiss (R4, tap consumed) returns to the list with the same cursor and updated HUD.")
    a("6. **CONFIRM on an unaffordable item** plays \"Geld first, sellsword.\" (exact) and **stays in the menu**. "
      "The row stays **enabled**. The line is silent: no `sfx_error` and no `sfx_buy` (12:12 PT).")
    a("7. **CONFIRM when the stack is already 9** plays \"Your pack's full.\" (exact, Pass 7 §7, string id `CH1_STALL_05`) "
      "and **stays in the menu**. The row stays **enabled**. Silent: no `sfx_error` and no `sfx_buy`. Edric remains in the menu.")
    a("8. **LEAVE** (row 5, ruled) or footer **BACK** / CANCEL plays the farewell box: \"Back before dusk.\" / \"I close at the bell.\" (exact). Dismiss returns to the field.")
    a("")
    a("Every reply box after a buy is **modal**, so a second tap advances the box instead of buying again. That is the double-buy guard. "
      "Brad or QC still needs to confirm it on a device.")
    a("")
    a("## Quantity (M1, ruled 12:08 PT)")
    a("- **Qty 1 per CONFIRM.** No quantity stepper (rejected). "
      "Buying three DRAUGHTs is three confirms, with the result box between each. "
      "The result box is modal (R4): the dismiss tap is consumed and cannot also confirm the next buy.")
    a("")
    a("## Column (CC-01, same rects as battle)")
    a("- Rows 1–2: DRAUGHT, BITTERS. **Ruled row format** `DRAUGHT   25G` / `BITTERS   20G` "
      "(name padded to 8, then the price right-aligned with G, 13 chars, F1 font rules).")
    a("- Rows 3–4: empty, no hit area.")
    a("- Row 5: **LEAVE** (ruled; keeps the battle column layout). Same action as footer BACK / CANCEL.")
    a("- Footer: PAGE_L / PAGE_R **greyed** (one page in M1). CONFIRM on them = `sfx_error` (11:12 PT live hook). BACK = leave.")
    a("- Left-hand mode swaps bars, same as battle. REPEAT and SPEED are unused outside battle (Pass 11 §6) and are not drawn.")
    a("- **R1 fallback:** if a top inset is reported and 364 pt no longer fits, the footer moves to the opposite bar, bottom-aligned with row 5; the 5 rows stay centred in the thumb bar. Same rule and math as battle. Rects for the lead device are in the R1 table below. Not drawn as a seventh sheet panel.")
    a("")
    a("## GELD counter (ruled 12:08 PT)")
    a("- **Top of the opposite side bar**, top-aligned with row 1, same column width (188.33 pt), **not a hit target** (takes no taps).")
    a("- **8×8 font.** The sheet draws it at font ×3 for placement readability; Brad/QC still check ×3 and ×4 on a device.")
    a("- Line 1: `GELD`.")
    a("- Line 2: the amount, right-aligned. Cap is 999,999 (Pass 11 §5). No owned counts on this counter.")
    a("")
    a("## Confirm states")
    a("| State | Row | CONFIRM | SFX | After |")
    a("|---|---|---|---|---|")
    a("| Affordable, stack < 9 | enabled | buy qty 1, then box \"Good. Road's long.\" | `sfx_buy` on the successful buy only (12:12 PT; ~60 ms PLACEHOLDER; hook silent until SL QA) | dismiss returns to the list |")
    a("| Can't afford | enabled | box \"Geld first, sellsword.\" | silent (no `sfx_error`, no `sfx_buy`) | stays in the menu |")
    a("| Stack already 9 | enabled | box \"Your pack's full.\" (`CH1_STALL_05`, STALL KEEPER, standard field box) | silent (no `sfx_error`, no `sfx_buy`) | stays in the menu |")
    a("| LEAVE / BACK | enabled | farewell box \"Back before dusk.\" / \"I close at the bell.\" | — | dismiss returns to the field |")
    a("| Greyed PAGE_L / PAGE_R | greyed | none | `sfx_error` only | stays in the menu |")
    a("")
    a("Unaffordable and full-stack rows stay **ENABLED**. That is intentional and **not** the greyed-control rule. "
      "Greyed means \"cannot be chosen and gets `sfx_error` only\" (CALL with no companion, 0-charge spells, field-only BEDROLL, greyed RUN, greyed PAGE). "
      "Here the SL specified a spoken failure, so the cursor can land and CONFIRM is a real confirm.")
    a("")
    a("## Bag full (Pass 9 §2, ruled 12:08 PT)")
    a("- ITEMS cap is **16 kinds, up to 9 of each** (LOCKED, Pass 9 §2; restated Pass 11 §5). A buy that would make the 10th copy of DRAUGHT or BITTERS cannot be granted.")
    a("- C2 (decisions log) says item *display* stacks cap at 99 and uses a 2-digit field (`DRAUGHT : 9` is the worked example). The design cap is 9. This sheet enforces 9.")
    a("- The row stays enabled. CONFIRM shows the STALL KEEPER line \"Your pack's full.\" (exact, Pass 7 §7) and stays in the menu. No `sfx_error`. "
      "String id `CH1_STALL_05` (Code Lead).")
    a("")
    a("## Boxes")
    a("- Field 28×3 at (8,160), modal (R4). Speaker tag `STALL KEEPER` (12 chars, the cap) in the top border, no portrait. "
      "All five stall boxes are exact Pass 7 §7 strings. Hold-to-speed text applies; these are not hold boxes.")
    a("- **CANCEL while a box is up advances it**, the same as CONFIRM, and never skips hold boxes (ruled 12:08 PT).")
    a("- Every reply box after a buy is modal, so a second tap advances the box instead of buying again (double-buy guard). Brad or QC still needs to confirm it on a device.")
    a("- Town music does not change: there is no shop cue (12:12 PT).")
    a("")
    a("## Input parity (shop uses the locked abstract map; no new actions)")
    a("| Action | Touch (shop) | Pad (default) | Keyboard |")
    a("|---|---|---|---|")
    a("| UP / DOWN | Tap a row to move the cursor (Q1) | D-pad / left stick | Arrows and WASD |")
    a("| CONFIRM | Tap the highlighted row; tap anywhere when a box is up (R4) | bottom face (`JOY_BUTTON_A`) | Enter / Z |")
    a("| CANCEL | Footer BACK or row 5 LEAVE: farewell box, then field. When a box is up: same as CONFIRM (advance, not a skip of a hold box) | right face (`JOY_BUTTON_B`) | Esc / X |")
    a("| PAGE_L / PAGE_R | Footer, greyed in M1; CONFIRM = `sfx_error` | L / R shoulders | Q / E |")
    a("| MENU, PAUSE | Unused while the shop is open (PAUSE never from Esc in a menu) | — | — |")
    a("| REPEAT, SPEED | Unused outside battle (Pass 11 §6) | — | — |")
    a("")
    a("Nintendo-layout CONFIRM/CANCEL swap is unchanged. Touch never needs a pad.")
    a("")
    a("## Hit areas (iPhone 15/16, ×4)")
    for p in plist:
        a(f"### {p.title}")
        if p.box_text:
            a(f"Box: `[{p.box_text[0]}]` " + " / ".join(f'"{x}"' for x in p.box_text[2]) + " (Pass 7 §7, exact)")
        a("")
        L.extend(table(p))
        a("")
    a("### R1 fallback (top inset 20 pt): footer only, same rows as panel B")
    a("Not drawn on the sheet. Footer moves to the opposite (left) bar, bottom-aligned with row 5. Item rows stay in the thumb bar, recentred.")
    a("")
    L.extend(table(r1))
    a("")
    a("## Needs on-device checks (Brad / QC / TestFlight)")
    a("- Rapid double-tap / double-buy guard: every post-buy reply box is modal, so a second tap must advance the box and must not purchase again. Confirm this on a device. The result box must consume the dismiss tap (R4) so it cannot also confirm the next buy.")
    a("- Box-dismiss tap leaking into a buy: same gate, on intro, result, fail, pack-full and farewell boxes.")
    a("- Thumb reach for LEAVE on row 5 (and for BACK in the R1 opposite-bar footer).")
    a("- Readability of GELD numbers at ×4 (16 Pro, 10.7 pt glyphs if F1 is applied to the HUD later) and ×3 (iPhone 11). The sheet HUD is drawn at font ×3.")
    a("- error SFX loudness and feel on greyed PAGE in the shop, on an iPhone speaker (owner Brad/QC; same check as battle).")
    a("")
    a("## Still open / PLACEHOLDER (not stall-menu proposals)")
    a("- Stall scene and keeper/stall positions are PLACEHOLDER (no bible tile).")
    a("- `sfx_buy` length is about 60 ms (PLACEHOLDER). The hook stays silent until the sound passes SL QA (12:12 PT).")
    a("- This sheet is not covered by `check_layout.py` yet.")
    a("")
    open(os.path.join(UI, "spec", "shop.md"), "w").write("\n".join(L) + "\n")


if __name__ == "__main__":
    plist = panels()
    r1 = r1_panel()
    shop_md(plist, r1)
    out = os.path.join(UI, "screens", "shop", "shop-buy.svg")
    write_sheet(plist, out, png="--no-png" not in sys.argv)
    print("wrote spec/shop.md,", os.path.relpath(out, os.path.join(UI, "..", "..")), "and .png")
