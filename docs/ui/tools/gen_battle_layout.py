#!/usr/bin/env python3
"""Generate docs/ui/layouts/iphone15-landscape-battle.svg (+ .png via rsvg-convert)
and docs/ui/spec/battle.md from battle_layout_model.py. M1-07 proof sample.
Usage: python3 docs/ui/tools/gen_battle_layout.py   (from repo root or anywhere)"""
import os, subprocess, sys
from xml.sax.saxutils import escape as E
sys.path.insert(0, os.path.dirname(__file__))
import battle_layout_model as M

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_SVG = os.path.join(ROOT, "docs/ui/layouts/iphone15-landscape-battle.svg")
OUT_PNG = OUT_SVG[:-4] + ".png"
OUT_MD = os.path.join(ROOT, "docs/ui/spec/battle.md")

m = M.build(); S = M.S; K = m["k"]; SAFE = m["safe"]; IMG = m["img"]
DW, DH = M.DEV_PT
pt = lambda v: v / S
f = lambda v: f"{v:.2f}".rstrip("0").rstrip(".")
def r_pt(r): return tuple(pt(v) for v in r)
def gp(r):  # game px rect -> device px rect
    return M.g2px(IMG, K, r)

FONT = "DejaVu Sans, Arial, sans-serif"
C = dict(bezel="#1b1b1f", screen="#0d0f14", inset="#e0484f", safe="#2e8b57", letter="#151826",
         img="#3a3f55", prim="#2f6fdf", prim_hi="#ffd23f", dis="#6b6f7a", sec="#ffffff",
         region="#9aa0b5", txt="#f4f4f4", dim="#ffb347", note="#222")

out = []
def add(s): out.append(s)
def text(x, y, s, size=9, fill=C["txt"], anchor="start", weight="normal", extra=""):
    add(f'<text x="{f(x)}" y="{f(y)}" font-family="{FONT}" font-size="{size}" fill="{fill}" '
        f'text-anchor="{anchor}" font-weight="{weight}" {extra}>{E(s)}</text>')
def rect(x, y, w, h, fill="none", stroke="none", sw=1, rx=0, extra=""):
    add(f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="{rx}" fill="{fill}" '
        f'stroke="{stroke}" stroke-width="{sw}" {extra}/>')

def sz(r):  # label "W x H pt (w x h px)"
    return f"{f(pt(r[2]))}×{f(pt(r[3]))} pt ({r[2]}×{r[3]} px)"

def panel(p, ox, oy):
    add(f'<g id="panel-{p.key}" data-panel="{p.key}" data-island="{p.island}" data-hand="{p.hand}" '
        f'data-mode="{p.mode}" data-dev-px="{M.DEV_PX[0]},{M.DEV_PX[1]}" data-scale-pt="{S}" '
        f'data-k="{K}" transform="translate({ox},{oy})">')
    text(0, -14, p.title, 13, C["note"], weight="bold")
    # device body + screen
    rect(-12, -12, DW + 24, DH + 24, C["bezel"], rx=66)
    rect(0, 0, DW, DH, C["screen"], rx=55, extra='data-region="screen"')
    # insets
    L, R, T, B = (M.INSETS_PT[k] for k in ("left", "right", "top", "bottom"))
    hatch = 'fill="url(#hatch)" opacity="0.9"'
    add(f'<rect data-region="inset-left" x="0" y="0" width="{L}" height="{DH}" {hatch}/>')
    add(f'<rect data-region="inset-right" x="{DW-R}" y="0" width="{R}" height="{DH}" {hatch}/>')
    add(f'<rect data-region="inset-bottom" x="{L}" y="{DH-B}" width="{DW-L-R}" height="{B}" {hatch}/>')
    # safe area outline
    sx, sy, sw_, sh = r_pt(SAFE)
    add(f'<rect data-region="safe" data-px="{",".join(map(str,SAFE))}" x="{f(sx)}" y="{f(sy)}" width="{f(sw_)}" '
        f'height="{f(sh)}" fill="{C["letter"]}" stroke="{C["safe"]}" stroke-width="1.5" stroke-dasharray="5 3"/>')
    # dynamic island + home indicator (approximate drawing, not a measurement)
    ix = 11 if p.island == "left" else DW - 11 - 37.33
    rect(ix, DH / 2 - 63, 37.33, 126, "#000", "#555", 1, rx=18)
    text(ix + 18.7, DH / 2 + 3, "DYNAMIC ISLAND", 6.5, "#bbb", "middle",
         extra=f'transform="rotate(-90 {f(ix+18.7)} {f(DH/2)})"')
    rect(DW / 2 - 110, DH - 9, 220, 5, "#ddd", rx=2.5)
    text(DW / 2, DH - 13, "home indicator (approx. drawing)", 6.5, "#ddd", "middle")
    # inset labels
    for xx in ((L / 2), (DW - R / 2)):
        text(xx, 40, "INSET", 7, "#fff", "middle", "bold")
        text(xx, 50, "59 pt", 7, "#fff", "middle"); text(xx, 59, "177 px", 7, "#fff", "middle")
    text(DW / 2 + 140, DH - 3, "bottom inset 21 pt (63 px) · top inset 0", 6.5, "#fff", "start")
    # game image
    gx, gy, gw, gh = r_pt(IMG)
    add(f'<rect data-region="image" data-px="{",".join(map(str,IMG))}" x="{f(gx)}" y="{f(gy)}" '
        f'width="{f(gw)}" height="{f(gh)}" fill="{C["img"]}" stroke="#fff" stroke-width="0.75"/>')
    text(gx + 4, gy + 9, f"GAME IMAGE 256×224 ×{K} = {IMG[2]}×{IMG[3]} px = {f(gw)}×{f(gh)} pt "
         "(PLACEHOLDER scene; no art)", 6.5, "#fff")
    # party + companions (non-targets in this state)
    for name, g in M.PARTY:
        x, y, w, h = r_pt(gp(g)); rect(x, y, w, h, "#4c6a8a", "#9cc", 0.6)
        text(x + w / 2, y + h / 2 + 2.5, name, 7, "#fff", "middle")
    for name, g in M.COMPANIONS:
        x, y, w, h = r_pt(gp(g)); rect(x, y, w, h, "#5d7a5d", "#9c9", 0.6)
    tx, ty, _, _ = r_pt(gp((196, 140, 0, 0)))
    text(tx, ty, "party 24×32 + companions 16×16", 5.5, "#cde", "end")
    text(tx, ty + 7, "(PLACEHOLDER pos; not FIGHT targets)", 5.5, "#cde", "end")
    # enemies (sprite block)
    for eid, lab, g in M.ENEMIES:
        x, y, w, h = r_pt(gp(g)); rect(x, y, w, h, "#7a4848", "#e99", 0.6)
        text(x + w / 2, y + h / 2 + 2.5, lab, 5.5, "#fff", "middle")
    # locked dialogue layout regions (no-touch)
    for nm, g, col, lbl in [("box", M.BOX, "#2b2b44", "TEXT BOX window 8,160 240×56 (28×3; text area 16,168 224×40) - NO TOUCH TARGETS"),
                            ("portrait_window", M.PORTRAIT_WIN, "#3d2b44", "PORTRAIT WIN 8,96 56×64"),
                            ("portrait_art", M.PORTRAIT_ART, "#5a3f66", "ART 16,104 40×48"),
                            ("tag", M.TAG, "#665c2b", "TAG x72,y160 ≤96×8 (top border)"),
                            ("prompt", M.PROMPT, "#888", "")]:
        dp = gp(g); x, y, w, h = r_pt(dp)
        add(f'<rect data-region="no-touch-{nm}" data-game="{",".join(map(str,g))}" data-px="{",".join(map(str,dp))}" '
            f'x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="{col}" stroke="{C["region"]}" '
            f'stroke-width="0.6" stroke-dasharray="2 1.5" opacity="0.92"/>')
        if nm == "box": text(x + 4, y + h - 5, lbl, 6, "#ddd")
        elif nm == "portrait_window": text(x + 2, y + 7, lbl, 5, "#ddd")
        elif nm == "portrait_art": text(x + w / 2, y + h / 2 + 2, lbl, 4.6, "#eee", "middle")
        elif nm == "tag": text(x + 2, y + h - 2.5, lbl, 5, "#fff")
    tbx, tby, _, _ = r_pt(gp(M.TEXT_AREA))
    text(tbx + 76, tby + 14, "(battle message / tutorial boxes use this window; content = SL)", 5.5, "#bbb")
    # side bars
    bx, by, bw, bh = r_pt(p.empty_bar)
    text(bx + bw / 2, by + 120, "EMPTY SIDE BAR", 8, "#9a9", "middle", "bold")
    text(bx + bw / 2, by + 131, f"{f(bw)} pt ({p.empty_bar[2]} px) wide", 7, "#9a9", "middle")
    text(bx + bw / 2, by + 141, "battle: nothing tappable", 7, "#9a9", "middle")
    text(bx + bw / 2, by + 151, "(field: virtual D-pad lives here)", 7, "#9a9", "middle")
    if p.mode == "target":
        text(bx + bw / 2, by + 180, "FIGHT ▸ choose target", 8, C["prim_hi"], "middle", "bold")
        text(bx + bw / 2, by + 191, "non-interactive breadcrumb (PROPOSAL)", 6.5, "#ccc", "middle")
        text(bx + bw / 2, by + 201, "tap a target = move cursor", 6.5, "#ccc", "middle")
        text(bx + bw / 2, by + 210, "tap highlighted target = CONFIRM", 6.5, "#ccc", "middle")
    # targets
    for t in p.targets:
        x, y, w, h = r_pt(t.px)
        meta = (f'data-target="{t.id}" data-kind="{t.kind}" data-state="{t.state}" data-min="{t.min_pt}" '
                f'data-px="{",".join(map(str,t.px))}"' + (f' data-game="{",".join(map(str,t.game))}"' if t.game else ""))
        if t.kind == "primary":
            fill = C["dis"] if t.state == "disabled" else C["prim"]
            stroke = C["prim_hi"] if t.state == "highlighted" else "#cfe0ff"
            add(f'<rect {meta} x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" rx="6" fill="{fill}" '
                f'stroke="{stroke}" stroke-width="{3 if t.state=="highlighted" else 1}" '
                f'opacity="{0.55 if t.state=="disabled" else 1}"/>')
            big = h > 50
            text(x + w / 2, y + (h / 2 - 2 if big else 17), t.label + (" ▶" if t.state == "highlighted" and big else ""),
                 14 if big else 8.5, "#fff", "middle", "bold")
            if big:
                text(x + w / 2, y + h / 2 + 12, sz(t.px), 7.5, "#e6eeff", "middle")
            else:
                text(x + w / 2, y + 28, f"{f(pt(t.px[2]))}×{f(pt(t.px[3]))} pt", 6.3, "#e6eeff", "middle")
                text(x + w / 2, y + 37, f"{t.px[2]}×{t.px[3]} px", 6.3, "#e6eeff", "middle")
            if t.state == "disabled":
                text(x + w / 2, y + h - 4 if big else y + h - 1.5, "greyed", 6, "#eee", "middle")
        else:
            hi = t.state == "highlighted"
            add(f'<rect {meta} x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="none" '
                f'stroke="{C["prim_hi"] if hi else C["sec"]}" stroke-width="{2 if hi else 0.8}" stroke-dasharray="3 2"/>')
            text(x + w / 2, y + h + 6.5, f"{f(pt(t.px[2]))}×{f(pt(t.px[3]))} pt / {t.px[2]}px / {t.game[2]}gpx",
                 4.8, C["prim_hi"] if hi else "#fff", "middle")
            if hi:
                text(x + w / 2, y - 2, "▼ TARGET", 6, C["prim_hi"], "middle", "bold")
    # column dims
    cx = pt(p.bar[0]); col = [t for t in p.targets if t.kind == "primary"]
    top = pt(min(t.px[1] for t in col)); bot = pt(max(t.px[1] + t.px[3] for t in col))
    gxm = gx + gw + 4 if p.hand == "right" else gx - 4
    text(gxm, gy + gh / 2, "8 pt (24 px) image-to-column gap", 5.5, C["dim"], "middle",
         extra=f'transform="rotate(-90 {f(gxm)} {f(gy + gh / 2)})" dominant-baseline="middle"')
    if p.mode == "target":
        rows = [t for t in p.targets if t.id.startswith("tgt_row_")]
        for i in range(len(rows), M.ROWS):
            y0 = rows[0].px[1] + i * (M.ROW_PT + M.GAP_PT) * S
            x, y, w, h = r_pt((rows[0].px[0], y0, rows[0].px[2], M.ROW_PT * S))
            rect(x, y, w, h, "none", "#667", 0.8, rx=6, extra='stroke-dasharray="4 3"')
            text(x + w / 2, y + h / 2 + 3, "empty row: no hit area (3 targets only)", 7, "#99a", "middle")
    # dimension annotations below the device
    add('</g>')
    # right-hand annotation column
    ax = ox + DW + 30; ay = oy + 6
    lines = [("HIT AREAS (pt / device px @3x)", True)]
    for t in p.targets:
        r = t.px
        lines.append((f"{t.id}: {f(pt(r[0]))},{f(pt(r[1]))} {f(pt(r[2]))}×{f(pt(r[3]))} pt"
                      f" ({r[2]}×{r[3]} px){' [' + t.state + ']' if t.state != 'enabled' else ''}", False))
        if t.game:
            lines.append((f"   game px {t.game[0]},{t.game[1]} {t.game[2]}×{t.game[3]} (sprite 32×32 + 2 px pad)", False))
    lines += [("", False), ("COLUMN", True),
              (f"x {f(cx + (8 if p.hand=='right' else 0))}–{f(cx + (8 if p.hand=='right' else 0) + pt(col[0].px[2]))} pt, "
               f"y {f(top)}–{f(bot)} pt = {f(bot-top)} pt tall", False),
              ("5 × 56 + 4 × 8 + 8 + 44 = 364 pt; 8 pt slack in 372", False),
              (f"anchor: {'safe.right' if p.hand=='right' else 'safe.left'} edge, centred on safe centre Y", False)]
    for i, (s, b) in enumerate(lines):
        text(ax, ay + i * 11, s, 8 if not b else 9, C["note"], weight="bold" if b else "normal")


HEADER_H = 150; PANEL_H = 500; W = 1320
panels = m["panels"]
H = HEADER_H + PANEL_H * len(panels) + 230
add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
    f'data-units="pt" data-generator="docs/ui/tools/gen_battle_layout.py">')
add('<defs><pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">'
    f'<rect width="6" height="6" fill="{C["inset"]}" opacity="0.35"/><line x1="0" y1="0" x2="0" y2="6" '
    f'stroke="{C["inset"]}" stroke-width="2.5"/></pattern></defs>')
rect(0, 0, W, H, "#f3f1ea")
text(30, 34, "The Hollowing · M1-07 proof sample · Battle · iPhone 15/16 class (non-Pro) landscape", 20, C["note"], weight="bold")
hdr = [
    "Device 2556×1179 px @3x = 852×393 pt. Safe-area insets (UIKit, landscape, iOS 17/18): L 59 / R 59 / T 0 / B 21 pt "
    "(source: useyourloaf.com 'iPhone 15 Screen Sizes', simulator-measured). Safe area 734×372 pt = 2202×1116 px.",
    "Scale = largest integer of 256×224 in the LIVE safe area (device px): min(2202/256, 1116/224) = min(8, 4) = ×4 → 1024×896 px "
    "(341.33×298.67 pt). ×5 = 1280×1120 px needs 1120 > 1116 → does not fit.",
    "Image centred in safe area: x 766–1790 px (255.33–596.67 pt), y 110–1006 px (36.67–335.33 pt). Side bars 589 px = 196.33 pt each. "
    "Column = bar − 8 pt image-side margin = 188.33 pt (565 px), flush to the safe edge.",
    "Legend: red hatch = safe-area inset (nothing allowed) · green dashed = safe area · navy = letterbox/pillarbox (region-tinted) · "
    "blue = PRIMARY side-bar target · white/yellow dashed = SECONDARY in-image padded target · lilac dashed = locked dialogue regions (no touch).",
    "Highlight (yellow) = current cursor. Confirm = second tap on the highlighted item (no Confirm button). Dynamic Island / home indicator drawn "
    "approximately; insets are the binding numbers. Display Zoom unsupported for M1.",
]
for i, s in enumerate(hdr): text(30, 58 + i * 15, s, 9.2, C["note"])
for i, p in enumerate(panels):
    panel(p, 48, HEADER_H + 30 + i * PANEL_H)
# device table
ty = HEADER_H + PANEL_H * len(panels) + 20
text(30, ty, "Device sheet worked examples (runtime always uses the live safe area; CC-01). Insets Apple iOS 17/18.", 11, C["note"], weight="bold")
cols = ["Device", "px @", "pt", "insets L/R/T/B pt", "safe pt", "scale", "image px", "side bar pt", "column w pt", "footer btn w pt", "col 364 pt slack"]
xs = [30, 300, 400, 480, 590, 670, 715, 800, 880, 965, 1060]
for x, c in zip(xs, cols): text(x, ty + 18, c, 8.5, C["note"], weight="bold")
for j, d in enumerate(M.DEVICES):
    r = M.device_row(*d)
    vals = [r["name"], f'{r["px"][0]}×{r["px"][1]} @{r["s"]}x', f'{r["pt"][0]}×{r["pt"][1]}', "/".join(map(str, r["ins"])),
            f'{f(r["safe_pt"][0])}×{f(r["safe_pt"][1])}', f'×{r["k"]}', f'{r["img"][2]}×{r["img"][3]}', f(r["bar_pt"]),
            f(r["col_w_pt"]), f(r["foot_w_pt"]), f'{f(r["v_slack"])} pt']
    for x, v in zip(xs, vals): text(x, ty + 33 + j * 14, v, 8.5, C["note"])
notes = ["16 Pro: ×5 confirmed (1120 ≤ 1143 px). Bars 161.67 pt; column 153.67 pt; footer buttons 45.67 pt ≥ 44 (1.67 pt spare); 17 pt vertical slack.",
         "Bible L3676/L3677 + CL unit test use bottom inset 20 pt (1119 / 1146 px safe height). Apple reports 21 pt → 1116 / 1143 px. Same scale result; ×5 misses by 4 px, not 1 px, on the 15/16.",
         "RISK: iOS 26 reportedly reports a 20 pt TOP inset in landscape (17-series confirmed 20/20). If the 15/16 reports 20/20 under iOS 26, safe height = 353 pt < 364 pt column. Verify on device."]
for i, s in enumerate(notes): text(30, ty + 100 + i * 14, s, 8.8, "#8a1f1f" if s.startswith("RISK") else C["note"])
add("</svg>")
open(OUT_SVG, "w").write("\n".join(out))
subprocess.run(["rsvg-convert", "-z", "3", "-o", OUT_PNG, OUT_SVG], check=True)
print("wrote", OUT_SVG, OUT_PNG)
