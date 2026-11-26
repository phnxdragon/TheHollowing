#!/usr/bin/env python3
"""M1-07 rule check. Parses the generated SVG (the artifact, not the model) and asserts
Pass 11 §2/§4/§6 + CC-01 touch rules. Exit 1 on any FAIL. WARN lines are risks, not failures.
Usage: python3 docs/ui/tools/check_layout.py [path/to/layout.svg]"""
import itertools, math, os, sys
from lxml import etree

RULES = dict(min_pt=44, battle_row_pt=56, footer_pt=44, gap_pt=8, col_total_pt=364, rows=5, footer_btns=3)
BASE = (256, 224)
APPLE_INSETS = dict(left=59, right=59, top=0, bottom=21)   # iPhone 15/16 landscape, iOS 17/18
here = os.path.dirname(os.path.abspath(__file__))
svg = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "layouts", "iphone15-landscape-battle.svg")
ns = {"s": "http://www.w3.org/2000/svg"}
doc = etree.parse(svg)
fails = 0; passes = 0
def ok(cond, msg):
    global fails, passes
    if cond: passes += 1; print("PASS", msg)
    else: fails += 1; print("FAIL", msg)
def R(s): return tuple(int(v) for v in s.split(","))
def inside(a, b): return a[0] >= b[0] and a[1] >= b[1] and a[0] + a[2] <= b[0] + b[2] and a[1] + a[3] <= b[1] + b[3]
def inter(a, b): return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]
def dist(a, b):
    dx = max(0, b[0] - (a[0] + a[2]), a[0] - (b[0] + b[2])); dy = max(0, b[1] - (a[1] + a[3]), a[1] - (b[1] + b[3]))
    return math.hypot(dx, dy)

panels = doc.findall(".//s:g[@data-panel]", ns)
ok(len(panels) == 4, f"4 panels present (found {len(panels)})")
for g in panels:
    P = g.get("data-panel"); S = int(g.get("data-scale-pt")); dev = R(g.get("data-dev-px")); k = int(g.get("data-k"))
    reg = {e.get("data-region"): e for e in g.iter() if e.get("data-region")}
    safe = R(reg["safe"].get("data-px")); img = R(reg["image"].get("data-px"))
    pre = f"[{P}]"
    exp_safe = (APPLE_INSETS["left"] * S, APPLE_INSETS["top"] * S,
                dev[0] - (APPLE_INSETS["left"] + APPLE_INSETS["right"]) * S, dev[1] - (APPLE_INSETS["top"] + APPLE_INSETS["bottom"]) * S)
    ok(safe == exp_safe, f"{pre} safe area {safe} == Apple insets 59/59/0/21 pt @3x {exp_safe}")
    kmax = min(safe[2] // BASE[0], safe[3] // BASE[1])
    ok(k == kmax == 4, f"{pre} scale x{k} is largest integer in safe area (x{kmax})")
    ok(not (BASE[0] * (k + 1) <= safe[2] and BASE[1] * (k + 1) <= safe[3]),
       f"{pre} x{k+1} ({BASE[0]*(k+1)}x{BASE[1]*(k+1)}) does not fit safe {safe[2]}x{safe[3]}")
    ok(img[2:] == (BASE[0] * k, BASE[1] * k) and inside(img, safe), f"{pre} image {img} is 256x224 x{k} and inside safe area")
    ok(img[0] - safe[0] == safe[0] + safe[2] - (img[0] + img[2]), f"{pre} image horizontally centred (bars equal)")
    tg = [e for e in g.iter() if e.get("data-target")]
    T = {e.get("data-target"): (e.get("data-kind"), R(e.get("data-px")), int(e.get("data-min")), e.get("data-state"),
                                R(e.get("data-game")) if e.get("data-game") else None) for e in tg}
    ok(len(T) == len(tg), f"{pre} target ids unique ({len(T)})")
    notouch = {n: R(e.get("data-px")) for n, e in reg.items() if n.startswith("no-touch-")}
    ok({"no-touch-box", "no-touch-portrait_window", "no-touch-tag", "no-touch-portrait_art"} <= set(notouch),
       f"{pre} locked dialogue regions drawn: box, portrait window, portrait art, tag")
    # locked §4 game-px values
    want = {"no-touch-box": (8, 160, 240, 56), "no-touch-portrait_window": (8, 96, 56, 64),
            "no-touch-portrait_art": (16, 104, 40, 48), "no-touch-tag": (72, 160, 96, 8)}
    for n, gv in want.items():
        ok(R(reg[n].get("data-game")) == gv, f"{pre} {n} game px == Pass 11 §4 {gv}")
    for tid, (kind, r, mn, st, gm) in T.items():
        w, h = r[2] / S, r[3] / S
        ok(w >= RULES["min_pt"] and h >= RULES["min_pt"], f"{pre} {tid} {w:.2f}x{h:.2f} pt >= 44x44")
        ok(h >= mn and (mn != 56 or w >= 56), f"{pre} {tid} meets its row minimum {mn} pt")
        ok(inside(r, safe), f"{pre} {tid} inside safe area (no inset)")
        if kind == "primary":
            ok(not inter(r, img), f"{pre} {tid} primary not over the game image")
        else:
            ok(inside(r, img), f"{pre} {tid} secondary lies inside the image")
            for n, nr in notouch.items():
                ok(not inter(r, nr), f"{pre} {tid} clear of {n}")
            ok(gm is not None and gm[2] * k == r[2] and img[0] + gm[0] * k == r[0], f"{pre} {tid} game-px rect matches device px")
    for (a, (_, ra, *_r)), (b, (_, rb, *_s)) in itertools.combinations(T.items(), 2):
        d = dist(ra, rb) / S
        ok(d >= RULES["gap_pt"] - 1e-9, f"{pre} gap {a}<->{b} = {d:.2f} pt >= 8")
    prim = sorted([v[1] for v in T.values() if v[0] == "primary"], key=lambda r: (r[1], r[0]))
    rows = [r for r in prim if r[3] / S >= 56]; foot = [r for r in prim if r[3] / S < 56]
    ok(len(foot) == 3, f"{pre} footer has PAGE_L, PAGE_R, BACK (3)")
    if g.get("data-mode") == "command":
        ok(len(rows) == 5, f"{pre} command column has 5 rows")
        ok(all("cmd_call" != t or T[t][3] == "disabled" for t in T), f"{pre} CALL is greyed")
    top = min(r[1] for r in prim); bot = max(r[1] + r[3] for r in prim)
    # column height uses the full 5-row slot even when fewer rows are live
    slot_h = (foot[0][1] + foot[0][3] - top) / S
    ok(abs(slot_h - RULES["col_total_pt"]) < 1e-9, f"{pre} column slot height {slot_h:.2f} pt == 364 pt (5x56+4x8+8+44)")
    ok(slot_h <= safe[3] / S, f"{pre} 364 pt fits safe height {safe[3]/S:.2f} pt (slack {safe[3]/S - slot_h:.2f})")
    hand = g.get("data-hand")
    bar = (img[0] + img[2], safe[0] + safe[2]) if hand == "right" else (safe[0], img[0])
    ok(all(bar[0] <= r[0] and r[0] + r[2] <= bar[1] for r in prim), f"{pre} whole column inside the {hand} side bar")
    edge = min(abs(r[0] - img[0] - img[2]) for r in prim) if hand == "right" else min(abs(img[0] - r[0] - r[2]) for r in prim)
    ok(edge / S >= 8, f"{pre} column-to-image gap {edge/S:.2f} pt >= 8")
    hi = [t for t, v in T.items() if v[3] == "highlighted"]
    ok(len(hi) >= 1, f"{pre} highlighted target(s): {hi}")

print("\n-- inset scenarios (WARN = risk, not a failure of this layout) --")
for name, ins in {"Apple iOS 17/18 (this layout) 59/59/0/21": (59, 59, 0, 21),
                  "Bible L3676 / CL unit test 59/59/0/20": (59, 59, 0, 20),
                  "iOS 26 reported 59/59/20/20": (59, 59, 20, 20),
                  "iOS 26 worst 59/59/20/21": (59, 59, 20, 21)}.items():
    sh = 393 - ins[2] - ins[3]; sw = 852 - ins[0] - ins[1]
    k = min(sw * 3 // 256, sh * 3 // 224); fit = sh >= 364
    print(("OK  " if fit else "WARN"), f"{name}: safe {sw}x{sh} pt, scale x{k}, column 364 pt {'fits' if fit else 'DOES NOT FIT'} (slack {sh-364} pt)")
print(f"\nRESULT: {passes} passed, {fails} failed")
sys.exit(1 if fails else 0)
