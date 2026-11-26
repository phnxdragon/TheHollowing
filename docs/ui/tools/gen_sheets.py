#!/usr/bin/env python3
"""Generate every UI sheet (SVG + PNG via rsvg-convert) from ui_model.py.
  docs/ui/layouts/<device>-landscape-battle.svg   device layout sheets
  docs/ui/screens/<screen>.svg                    battle sub-screens (iPhone 15/16 lead device)
Run: python3 docs/ui/tools/gen_sheets.py [--no-png]"""
import os, subprocess, sys
from xml.sax.saxutils import escape as E
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ui_model as M

UI = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
FONT = "DejaVu Sans, Arial, sans-serif"
C = dict(bezel="#1b1b1f", screen="#0d0f14", inset="#e0484f", safe="#2e8b57", letter="#151826", img="#3a3f55",
         prim="#2f6fdf", hi="#ffd23f", dis="#6b6f7a", sec="#ffffff", region="#9aa0b5", note="#222", dim="#ffb347")
fm = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")


class Doc:
    def __init__(self): self.o = []
    def add(self, s): self.o.append(s)
    def text(self, x, y, s, size=9, fill="#f4f4f4", anchor="start", weight="normal", extra="", font=FONT):
        self.add(f'<text x="{fm(x)}" y="{fm(y)}" font-family="{font}" font-size="{fm(size)}" fill="{fill}" '
                 f'text-anchor="{anchor}" font-weight="{weight}" {extra}>{E(s)}</text>')
    def rect(self, r, fill="none", stroke="none", sw=1, rx=0, extra=""):
        x, y, w, h = r
        self.add(f'<rect x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" rx="{fm(rx)}" fill="{fill}" '
                 f'stroke="{stroke}" stroke-width="{fm(sw)}" {extra}/>')


def csv(r): return ",".join(str(int(v)) for v in r)


def draw_panel(D, p, ox, oy, disp_w=852):
    d = p.device; S = d.s; W, H = d.pt
    f = disp_w / W; u = 1 / f                    # u: text scale so labels read the same size
    P = lambda r: tuple(v / S for v in r)
    G = lambda r: P(M.g2px(p.img, p.k, r))
    L, R, T, B = d.insets; T = M.R1_TOP_PT if p.fallback else T
    D.text(ox, oy - 14, p.title, 12.5, C["note"], weight="bold")
    D.add(f'<g id="{p.sheet}-{p.key}" data-panel="{p.key}" data-device="{d.id}" data-platform="{d.platform}" '
          f'data-dev-px="{d.px[0]},{d.px[1]}" data-scale-pt="{S}" data-insets="{L},{R},{T},{B}" '
          f'data-fallback="{int(p.fallback)}" data-k="{p.k}" data-hand="{p.hand}" data-mode="{p.mode}" '
          f'data-touch-ui="{int(p.touch_ui)}" data-island="{p.island}" data-round="{p.round}" data-party-changed="{int(p.party_changed)}" data-scripted="{int(p.scripted)}" data-gate="{p.gate}" data-context="{p.context}" data-box-portrait="{int(bool(p.box_text and p.box_text[1]))}" data-box-tag="{E(p.box_text[0]) if p.box_text else ""}" '
          f'data-box-lines="{E("|".join(p.box_text[2])) if p.box_text else ""}" data-msg-lines="{E("|".join(p.msg))}" data-msg-overflow="{E(p.msg_overflow)}" transform="translate({ox},{oy}) scale({fm(f)})">')
    if d.platform == "pc":
        D.rect((-14 * u, -14 * u, W + 28 * u, H + 28 * u), "#26262b", rx=8 * u)
        D.rect((0, 0, W, H), C["screen"], extra='data-region="screen"')
    else:
        D.rect((-12, -12, W + 24, H + 24), C["bezel"], rx=66)
        D.rect((0, 0, W, H), C["screen"], rx=55 if d.cutout == "island" else 40, extra='data-region="screen"')
    hatch = 'fill="url(#hatch)"'
    for nm, r in (("inset-left", (0, 0, L, H)), ("inset-right", (W - R, 0, R, H)),
                  ("inset-top", (L, 0, W - L - R, T)), ("inset-bottom", (L, H - B, W - L - R, B))):
        if r[2] > 0 and r[3] > 0:
            D.add(f'<rect data-region="{nm}" x="{fm(r[0])}" y="{fm(r[1])}" width="{fm(r[2])}" height="{fm(r[3])}" {hatch}/>')
    D.rect(P(p.safe), C["letter"], C["safe"], 1.5 * u, extra=f'data-region="safe" data-px="{csv(p.safe)}" stroke-dasharray="5 3"')
    if d.cutout != "none":
        if d.cutout == "island":
            cw, ch, cx = 37.33, 126, (11 if p.island == "left" else W - 11 - 37.33)
            D.rect((cx, H / 2 - ch / 2, cw, ch), "#000", "#555", 1, rx=18)
            lab = "DYNAMIC ISLAND"
        else:
            cw, ch = 30, 209
            cx = 0 if p.island == "left" else W - cw
            D.rect((cx, H / 2 - ch / 2, cw, ch), "#000", "#555", 1, rx=10)
            lab = "NOTCH"
        D.text(cx + cw / 2, H / 2 + 2, lab, 6.5, "#bbb", "middle", extra=f'transform="rotate(-90 {fm(cx+cw/2)} {fm(H/2)})"')
        D.rect((W / 2 - 110, H - 9, 220, 5), "#ddd", rx=2.5)
        D.text(W / 2, H - 12, "home indicator (approx.)", 6, "#ddd", "middle")
        for xx, v in ((L / 2, L), (W - R / 2, R)):
            D.text(xx, 40, "INSET", 7, "#fff", "middle", "bold")
            D.text(xx, 50, f"{v} pt", 7, "#fff", "middle"); D.text(xx, 59, f"{v*S} px", 7, "#fff", "middle")
        D.text(L + 4, H - 3, f"bottom inset {B} pt ({B*S} px) · top inset {T} pt" + (" (R1 fallback case)" if p.fallback else ""),
               6.5, "#fff")
    # image
    ix, iy, iw, ih = P(p.img)
    D.rect((ix, iy, iw, ih), C["img"], "#fff", 0.75 * u, extra=f'data-region="image" data-px="{csv(p.img)}"')
    D.text(ix + 3 * u, iy + 8 * u, f"256×224 ×{p.k} = {p.img[2]}×{p.img[3]} px = {fm(iw)}×{fm(ih)} pt · PLACEHOLDER scene",
           6 * u, "#fff")
    # sprites
    for i, (nm, g) in enumerate(M.PARTY):
        x, y, w, h = G(g)
        D.rect((x, y, w, h), "#4c6a8a", "#9cc", 0.6, extra=f'data-region="sprite-party-{i}" data-game="{csv(g)}"')
        D.text(x + w / 2, y + h / 2 + 2 * u, nm if len(nm) <= 4 else nm[:3], 5.5 * u, "#fff", "middle")
    for i, (nm, g) in enumerate(M.COMPANIONS):
        x, y, w, h = G(g); D.rect((x, y, w, h), "#5d7a5d", "#9c9", 0.6, extra=f'opacity="0.85" data-region="sprite-comp-{i}" data-game="{csv(g)}"')
    for i, (nm, g) in enumerate(p.enemies):
        x, y, w, h = G(g)
        D.rect((x, y, w, h), "#7a4848", "#e99", 0.6, extra=f'data-region="sprite-enemy-{i}" data-game="{csv(g)}"')
        D.text(x + w / 2, y + h / 2 + 2 * u, nm, 5 * u, "#fff", "middle")
    # battle message box (G-04): top-left, no touch; enemy slots start at y >= 48
    if p.mode != "gameover":
        mx, my, mw, mh = G(M.MSG_BOX)
        D.add(f'<rect data-region="no-touch-msgbox" data-game="{csv(M.MSG_BOX)}" data-px="{csv(M.g2px(p.img, p.k, M.MSG_BOX))}" x="{fm(mx)}" '
              f'y="{fm(my)}" width="{fm(mw)}" height="{fm(mh)}" fill="#1c2a6a" stroke="{C["region"]}" stroke-width="{fm(0.6*u)}" stroke-dasharray="2 1.5" opacity="0.8"/>')
        D.text(mx + 2 * u, my + 9 * u, p.msg[0], 6 * u, "#ffe9a8", font="DejaVu Sans Mono, monospace", weight="bold")
        D.text(mx + 2 * u, my + 18 * u, p.msg[1], 6 * u, "#fff", font="DejaVu Sans Mono, monospace")
        if p.msg_overflow:
            D.text(mx, my + mh + 8 * u, f"FLAG: \"{p.msg_overflow}\" = 3rd line, does not fit 2×16 with speaker on line 1 (SL copy call)", 6 * u, "#ff6b6b", weight="bold")
        D.text(mx + mw - 2 * u, my + mh - 3 * u, "MSG BOX 8,8 144×32 (G-04, PLACEHOLDER)", 4.5 * u, "#ccc", "end")
    else:
        ix_, iy_, iw_, ih_ = P(p.img)
        D.text(ix_ + iw_ / 2, iy_ + ih_ / 2 - 30 * u, "GAME OVER · M41", 12 * u, "#e99", "middle", "bold")
        D.text(ix_ + iw_ / 2, iy_ + ih_ / 2 - 14 * u, ("input gate: 4.0 s (M41 first bar line)" if p.gate == "before" else "gate passed: rows live"), 7 * u, "#ccc", "middle")
    # dialogue box (Pass 11 §4). Battle boxes carry NO portrait (SL 09:34): no portrait window/art/tag regions in battle.
    up = p.box_text is not None
    regs = [("box", M.BOX), ("prompt", M.PROMPT)]
    if p.context != "battle":
        regs += [("portrait_window", M.PORTRAIT_WIN), ("portrait_art", M.PORTRAIT_ART), ("tag", M.TAG)]
    for nm, g in regs:
        x, y, w, h = G(g)
        col = {"box": "#1c2a6a" if up else "#2b2b44", "portrait_window": "#3d2b44", "portrait_art": "#5a3f66",
               "tag": "#665c2b", "prompt": "#888"}[nm]
        D.add(f'<rect data-region="no-touch-{nm}" data-game="{csv(g)}" data-px="{csv(M.g2px(p.img, p.k, g))}" x="{fm(x)}" '
              f'y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" fill="{col}" stroke="{C["region"]}" stroke-width="{fm(0.6*u)}" '
              f'stroke-dasharray="2 1.5" opacity="0.95"/>')
    bx, by, bw, bh = G(M.BOX)
    if up:
        tag, por, lines = p.box_text
        tx = G(M.TAG if por else (16, 160, 96, 8))
        D.text(tx[0] + 1 * u, tx[1] + 6 * u, tag, 6 * u, "#ffe9a8", weight="bold")
        ta = G(M.TEXT_AREA)
        for i, ln in enumerate(lines):
            D.text(ta[0], ta[1] + (10 + i * 12 * p.k / 3 * 0.75) * u, ln, 8 * u, "#fff", font="DejaVu Sans Mono, monospace")
        D.text(bx + bw - 4 * u, by - 3 * u, "BOX UP: modal (Pass 11 §6, R4) · no portrait in battle", 6 * u, C["hi"], "end", "bold")
    else:
        D.text(bx + 3 * u, by + bh - 4 * u, "TEXT BOX 8,160 240×56 (28×3) - NO TOUCH · battle: no portrait window/tag (SL 09:34)", 5 * u, "#ccc")
    # bars
    if p.touch_ui and p.col:
        empty = p.lb if p.hand == "right" else p.rb
        ex, ey, ew, eh = P(empty)
        D.text(ex + ew / 2, ey + 160 * u, "OPPOSITE BAR", 8 * u, "#9a9", "middle", "bold")
        D.text(ex + ew / 2, ey + 171 * u, f"{fm(ew)} pt ({empty[2]} px) · field: D-pad here", 6.5 * u, "#9a9", "middle")
        D.text(ex + ew / 2, ey + 181 * u, "REPEAT / SPEED here (A-03, Pass 11 §6)" if p.mode != "gameover" else "empty on game over (no taps)", 6.5 * u, C["dim"], "middle")
        if p.fallback:
            D.text(ex + ew / 2, ey + 191 * u, "R1 fallback footer at the bottom of this bar", 6.5 * u, C["dim"], "middle")
        if p.crumb:
            D.text(ex + ew / 2, ey + 215 * u, p.crumb[0], 8 * u, C["hi"], "middle", "bold")
            D.text(ex + ew / 2, ey + 226 * u, "breadcrumb, non-interactive (PROPOSAL)", 6 * u, "#ccc", "middle")
    elif not p.touch_ui:
        for bar in (p.lb, p.rb):
            ex, ey, ew, eh = P(bar)
            D.text(ex + ew / 2, ey + eh / 2, "pillarbox (region tint), no touch UI", 9 * u, "#9a9", "middle")
    # targets
    for t in p.targets:
        x, y, w, h = P(t.px)
        meta = (f'data-target="{t.id}" data-kind="{t.kind}" data-state="{t.state}" data-min="{t.min_pt}" data-px="{csv(t.px)}"'
                + (f' data-game="{csv(t.game)}"' if t.game else "") + (f' data-sprite="{csv(t.sprite)}"' if t.sprite else "")
                + (f' data-text="{E(t.text)}" data-font-n="{t.font_n}" data-glyph-px="{csv(t.glyph_px)}" data-font-src="{M.FONT_SHEET}" data-font-filter="{M.FONT_FILTER}"' if t.text else ""))
        if t.kind == "advance":
            D.add(f'<rect {meta} x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" fill="{C["hi"]}" fill-opacity="0.07" '
                  f'stroke="{C["hi"]}" stroke-width="{fm(1.2*u)}" stroke-dasharray="8 4"/>')
            D.text(x + w / 2, y + 26 * u, "TAP ANYWHERE in the safe area = advance box (CONFIRM). Tap is consumed.", 8 * u, C["hi"], "middle", "bold")
            continue
        if t.kind == "primary":
            fill = C["dis"] if t.state in ("disabled", "inert") else C["prim"]
            stroke = C["hi"] if t.state == "highlighted" else "#cfe0ff"
            op = 0.5 if t.state in ("disabled", "inert") else 1
            if t.id.startswith("a03_"):
                fill = "#7a5a1f" if t.state not in ("disabled", "inert") else C["dis"]
                stroke = C["dim"]
            D.add(f'<rect {meta} x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" rx="{fm(6*u if d.platform=="pc" else 6)}" '
                  f'fill="{fill}" stroke="{stroke}" stroke-width="{fm((3 if t.state=="highlighted" else 1)*u)}" opacity="{op}"'
                  + (' stroke-dasharray="4 2"' if t.id.startswith("a03_") else "") + '/>')
            big = t.min_pt >= 56
            if big and t.text:
                n = t.font_n; gh = M.FONT_PX * n / S; tw = len(t.text) * M.FONT_PX * n / S
                gx, gy = t.glyph_px; tx0 = x + (gx - t.px[0]) / S; ty0 = y + (gy - t.px[1]) / S
                D.add(f'<text x="{fm(tx0)}" y="{fm(ty0 + gh*0.9)}" font-family="DejaVu Sans Mono, monospace" font-size="{fm(gh)}" '
                      f'fill="#fff" textLength="{fm(tw)}" lengthAdjust="spacingAndGlyphs" xml:space="preserve">{E(t.text)}</text>')
                D.text(x + w - 4 * u, y + 9 * u, f"{fm(w)}×{fm(h)} pt · 8×8 font ×{n} ({fm(gh)} pt glyph)", 5 * u, "#e6eeff", "end")
                tag = {"disabled": "greyed", "inert": "inert: box up", "highlighted": "▶ highlighted"}.get(t.state, "")
                if tag: D.text(x + w - 4 * u, y + h - 4 * u, tag, 5.5 * u, C["hi"] if t.state == "highlighted" else "#eee", "end")
            elif big and t.id.startswith("rv_"):
                D.text(x + 8 * u, y + 17 * u, t.label, 11 * u, "#fff", weight="bold")
                D.text(x + w - 8 * u, y + 17 * u, f"{fm(w)}×{fm(h)} pt", 5.5 * u, "#e6eeff", "end")
                D.text(x + 8 * u, y + 32 * u, t.sub, 8.5 * u, "#fff")
                if t.flag: D.text(x + 8 * u, y + 46 * u, t.flag, 7 * u, C["dim"], weight="bold")
            elif big:
                D.text(x + w / 2, y + h / 2 - 3 * u, t.label + (" ▶" if t.state == "highlighted" else ""), 13 * u, "#fff", "middle", "bold")
                D.text(x + w / 2, y + h / 2 + 9 * u, f"{fm(w)}×{fm(h)} pt ({t.px[2]}×{t.px[3]} px)", 6.5 * u, "#e6eeff", "middle")
                tag = {"disabled": "greyed", "inert": "inert: box up"}.get(t.state, t.sub)
                if tag: D.text(x + w / 2, y + h / 2 + 18 * u, tag, 5.5 * u, "#eee", "middle")
            else:
                D.text(x + w / 2, y + 14 * u, t.label, 7.5 * u, "#fff", "middle", "bold")
                D.text(x + w / 2, y + 24 * u, f"{fm(w)}×{fm(h)} pt", 5.5 * u, "#e6eeff", "middle")
                D.text(x + w / 2, y + 32 * u, f"{t.px[2]}×{t.px[3]} px" + (" · greyed" if t.state == "disabled" else "")
                       + "", 5.5 * u, "#e6eeff", "middle")
        else:
            hi = t.state == "highlighted"
            D.add(f'<rect {meta} x="{fm(x)}" y="{fm(y)}" width="{fm(w)}" height="{fm(h)}" fill="none" '
                  f'stroke="{C["hi"] if hi else C["sec"]}" stroke-width="{fm((2 if hi else 0.8)*u)}" stroke-dasharray="3 2"/>')
            lab = f"{fm(w)}×{fm(h)}pt"
            if t.id.startswith("img_party"):
                D.text(x - 2 * u, y + h / 2 + 2 * u, lab, 4.5 * u, C["hi"] if hi else "#fff", "end")
            else:
                D.text(x + w / 2, y + h + 6 * u, f"{lab} / {t.game[2]}×{t.game[3]} gpx", 4.5 * u, C["hi"] if hi else "#fff", "middle")
            if hi and not t.id.startswith("img_party"):
                D.text(x + w / 2, y - 2 * u, "▼ TARGET", 5.5 * u, C["hi"], "middle", "bold")
    # column-to-image gap note
    if p.touch_ui and p.col:
        gxm = ix + iw + 4 * u if p.hand == "right" else ix - 4 * u
        D.text(gxm, iy + ih / 2, "8 pt gap to image", 5 * u, C["dim"], "middle",
               extra=f'transform="rotate(-90 {fm(gxm)} {fm(iy+ih/2)})" dominant-baseline="middle"')
    D.add("</g>")
    # annotation column (sheet units)
    ax = ox + disp_w + 30; ay = oy + 4
    lines = [("HIT AREAS: rect pt (x, y, w×h) · px", True)]
    for t in p.targets:
        r = P(t.px)
        lines.append((f"{t.id}: {fm(r[0])},{fm(r[1])} {fm(r[2])}×{fm(r[3])} pt · {t.px[2]}×{t.px[3]} px"
                      + (f" [{t.state}]" if t.state != "enabled" else ""), False))
        if t.game: lines.append((f"   game px {t.game[0]},{t.game[1]} {t.game[2]}×{t.game[3]} (pads sprite {csv(t.sprite)})", False))
    if not p.targets: lines.append(("none: no touch UI on this panel", False))
    if p.touch_ui and p.col:
        rows = p.col["rows"]; ft = p.col["footer"]
        top = rows[0][1] / S; bot = max(rows[-1][1] + rows[-1][3], ft[0][1] + ft[0][3]) / S
        lines += [("", False), ("COLUMN", True),
                  (f"rows x {fm(rows[0][0]/S)}–{fm((rows[0][0]+rows[0][2])/S)} pt, y {fm(top)}–{fm(bot)} pt", False)]
        if p.fallback:
            lines.append((f"R1: rows 5×56+4×8 = 312 pt; footer in {'left' if p.hand=='right' else 'right'} bar, bottom-aligned", False))
        else:
            lines.append((f"5×56+4×8+8+44 = 364 pt; slack {fm(p.safe[3]/S - 364)} pt", False))
        lines.append((f"anchor: safe.{'right' if p.hand=='right' else 'left'}, centred on safe centre Y", False))
    lines.append((f"safe {fm(p.safe[2]/S)}×{fm(p.safe[3]/S)} pt · image ×{p.k}", False))
    for i, (s, b) in enumerate(lines):
        D.text(ax, ay + i * 10.5, s, 7.6 if not b else 8.6, C["note"], weight="bold" if b else "normal")


def sheet(name, title, header, panels, out_svg, png=True):
    D = Doc(); HEAD = 40 + 14 * len(header) + 30
    ph = [p.device.pt[1] * 852 / p.device.pt[0] + 75 for p in panels]
    ph = [max(h, 230) for h in ph]
    Wd = 1360; Ht = HEAD + sum(ph) + 40
    D.add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{Wd}" height="{Ht}" viewBox="0 0 {Wd} {Ht}" data-units="pt" '
          f'data-sheet="{name}" data-generator="docs/ui/tools/gen_sheets.py">')
    D.add('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
          f'<rect width="6" height="6" fill="{C["inset"]}" opacity="0.35"/><line x1="0" y1="0" x2="0" y2="6" '
          f'stroke="{C["inset"]}" stroke-width="2.5"/></pattern></defs>')
    D.rect((0, 0, Wd, Ht), "#f3f1ea")
    D.text(30, 32, title, 19, C["note"], weight="bold")
    for i, s in enumerate(header): D.text(30, 54 + i * 14, s, 8.8, C["note"])
    y = HEAD + 26
    for i, p in enumerate(panels):
        p.sheet = name
        draw_panel(D, p, 48, y, 852)
        y += ph[i]
    D.add("</svg>")
    os.makedirs(os.path.dirname(out_svg), exist_ok=True)
    open(out_svg, "w").write("\n".join(D.o))
    if png: subprocess.run(["rsvg-convert", "-z", "2", "-o", out_svg[:-4] + ".png", out_svg], check=True)
    return out_svg


LEGEND = ("Legend: red hatch = safe-area inset (nothing allowed) · green dashed = live safe area · navy = letterbox/pillarbox "
          "(region-tinted, Pass 11 §2) · blue = PRIMARY side-bar target · dashed white/yellow = SECONDARY in-image padded target")
LEGEND2 = ("lilac dashed = locked dialogue regions (Pass 11 §4), no touch · yellow = highlighted (cursor). Confirm = 2nd tap on the "
           "highlighted item (Pass 11 §6). Every rect is also in the panel's data-* attributes, which check_layout.py reads.")


def dev_header(d):
    p = M.device_sheet(d.id)[0]; S = d.s
    h = [f"Device {d.px[0]}×{d.px[1]} px @{S}x = {d.pt[0]}×{d.pt[1]} pt. Insets L/R/T/B {'/'.join(map(str, d.insets))} pt "
         f"({'Apple UIKit landscape, iOS 17/18; source useyourloaf.com / safearea tables' if d.platform=='ios' else 'PC window, no insets'}). "
         f"Safe {p.safe[2]}×{p.safe[3]} px = {fm(p.safe[2]/S)}×{fm(p.safe[3]/S)} pt.",
         f"Scale ×{p.k} from the live safe area (Pass 11 §2, CC-01): min({p.safe[2]}/256, {p.safe[3]}/224) = {p.k}. ×{p.k+1} = "
         f"{256*(p.k+1)}×{224*(p.k+1)} px does not fit. Image at {p.img[0]},{p.img[1]} px; side bars {p.lb[2]} px = {fm(p.lb[2]/S)} pt.",
         LEGEND, LEGEND2]
    if d.platform == "ios":
        h.append("Landscape-left/right: cutout side flips; insets are symmetric, so no rect changes on rotation. Display Zoom unsupported for M1. "
                 "Status bar hidden in-game (R1). Cutout/home-indicator shapes approximate; insets are the binding numbers.")
    else:
        h.append("PC: no insets, no orientation. 1 pt = 1 DIP (100% scaling); at 125–150% scaling the DIP column is larger in px. "
                 "Touchscreen PC: column width capped at 240 DIP (LOCKED, decisions log); both surfaces work (Pass 11 §6). Showing it after the first touch is a PROPOSAL.")
    return h


def main(png=True):
    out = []
    names = {"iphone15": "iphone15", "iphone16pro": "iphone16pro", "iphone11": "iphone11", "win1080": "windows-1080p"}
    for dev, fn in names.items():
        d = M.DEVICES[dev]
        out.append(sheet(fn, f"The Hollowing · UI device sheet · Battle · {d.name}", dev_header(d), M.device_sheet(dev),
                         os.path.join(UI, "layouts", f"{fn}-landscape-battle.svg"), png))
    d = M.DEVICES["iphone15"]
    titles = {"battle-spell": "SPELL list (STONE / BRACE) and STONE targeting", "battle-item": "ITEM list and paging",
              "battle-targeting": "Targeting states: enemy, party (R3), ALL, Ch 1 solo",
              "battle-run-blocked": "RUN blocked against the boss",
              "battle-game-over": "Game over (M41): WAKE AT CHECKPOINT / LOAD SAVE (G-02)", "battle-modal-box": "Modal boxes (R4) and command enable",
              "battle-repeat-speed": "REPEAT review, greyed states, SPEED (A-03, Pass 11 §6 / §7)"}
    for name, panels in M.screens().items():
        hdr = [f"Lead device iPhone 15/16 (non-Pro), 852×393 pt, insets 59/59/0/21 pt, ×4. Same column rects as the device sheet. "
               f"Strings: bible-exact where cited; list rows use the C2 formats (Pass 11 §6) in the 8×8 font at the largest integer scale that fits; bag contents/positions PLACEHOLDER.",
               LEGEND, LEGEND2,
               "In-image list/command windows are not drawn: their pixel layout isn't in the bible yet (SL). When locked, their rows "
               "become padded secondary targets like the sprites here."]
        out.append(sheet(name, f"The Hollowing · Battle · {titles[name]}", hdr, panels, os.path.join(UI, "screens", f"{name}.svg"), png))
    for o in out: print("wrote", os.path.relpath(o, os.path.join(UI, "..", "..")))


if __name__ == "__main__":
    main(png="--no-png" not in sys.argv)
