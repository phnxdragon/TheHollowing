#!/usr/bin/env python3
"""UI layout rule check (stdlib only). Parses the generated SVG sheets (the artifacts, not the
model) and asserts Pass 11 §2 / §4 / §6 + CC-01 + the SL's M1-07 rulings (R1-R4, Q1).
Exit 1 on any FAIL. WARN lines are risks, not failures.
Usage: python3 docs/ui/tools/check_layout.py [file.svg ...]   (default: docs/ui/layouts/*.svg + docs/ui/screens/*.svg)
       add -q to print only FAIL/WARN lines and the summary."""
import glob, itertools, math, os, sys
import xml.etree.ElementTree as ET

MIN_PT, ROW_PT, FOOTER_PT, GAP_PT, COL_PT, ROWS_ONLY_PT = 44, 56, 44, 8, 364, 312
BASE = (256, 224)
# Independent expectations (do not import the model): landscape insets L, R, T, B in pt, px per pt.
EXPECT = {
    "iphone15": dict(px=(2556, 1179), s=3, ins=(59, 59, 0, 21), k=4),
    "iphone16pro": dict(px=(2622, 1206), s=3, ins=(62, 62, 0, 21), k=5),
    "iphone11": dict(px=(1792, 828), s=2, ins=(48, 48, 0, 21), k=3),
    "iphone14": dict(px=(2532, 1170), s=3, ins=(47, 47, 0, 21), k=4),
    "win1080": dict(px=(1920, 1080), s=1, ins=(0, 0, 0, 0), k=4),
}
R1_TOP = 20
BOX = (8, 160, 240, 56); PORTRAIT_WIN = (8, 96, 56, 64); PORTRAIT_ART = (16, 104, 40, 48); TAG = (72, 160, 96, 8)
PARTY_XY = [(208, 8), (208, 48), (208, 88), (208, 128)]      # SL ruling R3, Pass 11 §6
COMP_X = 236                                                  # C1, Pass 11 §6: 4 px gap from the owner (ends x 231)
import re as _re
SPELL_RE = _re.compile(r"^[A-Z{}]{1,8} {0,7} [0-9]/[0-9]$")    # C2: name padded to 8, space, cur/max
ITEM_RE = _re.compile(r"^[A-Z{}]{1,8} {0,7}:[ 0-9][0-9]$")    # C2: name padded to 8, ':', count right-aligned 2
FONT_PX, TEXT_PAD_PT = 8, 8
MSG_BOX = (8, 8, 144, 32)                                     # G-04 battle message box (decisions log), PLACEHOLDER size
ENEMY_MIN_Y, ENEMY_MAX_X = 48, 160                            # G-04 slots y >= 48; ruling (7) left of x 160, 16 px grid
WARDEN_RECT = (48, 64, 64, 64)                                # ruling (7) + 03:12 amendment; formation_slots.csv WARDEN_1
EXPECT_FONT_N = {"iphone15": 5, "iphone16pro": 4, "iphone11": 3, "win1080": 2}   # F1, decisions log
FIELD_ONLY = {"BEDROLL", "CAMPKIT"}                            # C3: greyed in battle, tap does nothing
SVGNS = "{http://www.w3.org/2000/svg}"

here = os.path.dirname(os.path.abspath(__file__))
args = [a for a in sys.argv[1:] if not a.startswith("-")]
quiet = "-q" in sys.argv
files = args or sorted(glob.glob(os.path.join(here, "..", "layouts", "*.svg")) + glob.glob(os.path.join(here, "..", "screens", "*.svg"))) + [os.path.join(here, "..", "spec", "input-map.json")]

# LOCKED input map (Pass 11 §6 table + P1 physical mapping; decisions log batch-2, K1/P1). Independent of ui_model.
EXPECT_KEYS = {"UP": {"Up", "W"}, "DOWN": {"Down", "S"}, "LEFT": {"Left", "A"}, "RIGHT": {"Right", "D"},
               "CONFIRM": {"Enter", "Z"}, "CANCEL": {"Escape", "X"}, "MENU": {"C"}, "PAGE_L": {"Q"}, "PAGE_R": {"E"},
               "PAUSE": {"P", "Escape (field, nothing open)"}, "REPEAT": {"R"}, "SPEED": {"Tab"}}
EXPECT_SNES = {"CONFIRM": "A", "CANCEL": "B", "MENU": "X", "REPEAT": "Y", "PAGE_L": "L", "PAGE_R": "R", "PAUSE": "Start", "SPEED": "Select"}
EXPECT_GODOT = {"CONFIRM": "JOY_BUTTON_A", "CANCEL": "JOY_BUTTON_B", "MENU": "JOY_BUTTON_Y", "REPEAT": "JOY_BUTTON_X",
                "PAGE_L": "JOY_BUTTON_LEFT_SHOULDER", "PAGE_R": "JOY_BUTTON_RIGHT_SHOULDER", "PAUSE": "JOY_BUTTON_START", "SPEED": "JOY_BUTTON_BACK"}
def check_input_map(fn):
    import json
    P = f"[{os.path.basename(fn)}]"
    m = json.load(open(fn))["actions"]
    ok(set(m) == set(EXPECT_KEYS), f"{P} abstract actions = Pass 11 §6 set")
    for a, keys in EXPECT_KEYS.items():
        got = set(m.get(a, {}).get("keys", []))
        ok(got == keys, f"{P} {a} keys {sorted(got)} = {sorted(keys)}")
    for a, b in EXPECT_SNES.items():
        ok(m.get(a, {}).get("pad_snes") == b, f"{P} {a} SNES position {m.get(a, {}).get('pad_snes')} = {b}")
    for a, b in EXPECT_GODOT.items():
        ok(m.get(a, {}).get("pad_godot") == b, f"{P} {a} Godot index {m.get(a, {}).get('pad_godot')} = {b}")
    ok(m["CONFIRM"].get("nintendo_godot") == "JOY_BUTTON_B" and m["CANCEL"].get("nintendo_godot") == "JOY_BUTTON_A"
       and all("nintendo_godot" not in v for k, v in m.items() if k not in ("CONFIRM", "CANCEL")),
       f"{P} Nintendo layout swaps CONFIRM/CANCEL only")
    seen = {}
    for a, v in m.items():
        for k in v.get("keys", []):
            if k.startswith("Escape"): k = "Escape"
            seen.setdefault(k, set()).add(a)
    dup = {k: sorted(v) for k, v in seen.items() if len(v) > 1 and v != {"CANCEL", "PAUSE"}}
    ok(not dup, f"{P} no key bound to two actions (Esc CANCEL/PAUSE split is context-ruled) {dup}")
    pads = {}
    for a, v in m.items(): pads.setdefault(v.get("pad_godot"), set()).add(a)
    ok(all(len(v) == 1 for v in pads.values()), f"{P} no pad button bound to two actions")
fails = passes = warns = 0


def ok(cond, msg):
    global fails, passes
    if cond:
        passes += 1
        if not quiet: print("PASS", msg)
    else:
        fails += 1; print("FAIL", msg)


def warn(msg):
    global warns
    warns += 1; print("WARN", msg)


def R(s): return tuple(int(v) for v in s.split(","))
def inside(a, b): return a[0] >= b[0] and a[1] >= b[1] and a[0] + a[2] <= b[0] + b[2] and a[1] + a[3] <= b[1] + b[3]
def inter(a, b): return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]
def dist(a, b):
    dx = max(0, b[0] - (a[0] + a[2]), a[0] - (b[0] + b[2])); dy = max(0, b[1] - (a[1] + a[3]), a[1] - (b[1] + b[3]))
    return math.hypot(dx, dy)


def check_panel(fn, g):
    dev = g.get("data-device"); P = f"[{fn}:{g.get('data-panel')}]"
    e = EXPECT.get(dev); ok(e is not None, f"{P} known device '{dev}'")
    if not e: return
    S = int(g.get("data-scale-pt")); px = R(g.get("data-dev-px")); k = int(g.get("data-k"))
    fb = g.get("data-fallback") == "1"; hand = g.get("data-hand"); mode = g.get("data-mode")
    touch = g.get("data-touch-ui") == "1"; plat = g.get("data-platform")
    ok(S == e["s"] and px == e["px"], f"{P} device {px} @{S}x matches {dev}")
    L, Rr, T, B = e["ins"]
    if fb: T = R1_TOP
    ok(R(g.get("data-insets")) == (L, Rr, T, B), f"{P} insets {g.get('data-insets')} == expected {L},{Rr},{T},{B} pt")
    reg = {}
    for el in g.iter():
        if el.get("data-region"): reg[el.get("data-region")] = el
    safe = R(reg["safe"].get("data-px")); img = R(reg["image"].get("data-px"))
    exp_safe = (L * S, T * S, px[0] - (L + Rr) * S, px[1] - (T + B) * S)
    ok(safe == exp_safe, f"{P} safe area {safe} == {exp_safe}")
    kmax = min(safe[2] // BASE[0], safe[3] // BASE[1])
    ok(k == kmax and (fb or k == e["k"]), f"{P} scale x{k} = largest integer in live safe area (x{kmax}; device table x{e['k']})")
    ok(not (BASE[0] * (k + 1) <= safe[2] and BASE[1] * (k + 1) <= safe[3]), f"{P} x{k+1} does not fit")
    ok(img[2:] == (BASE[0] * k, BASE[1] * k) and inside(img, safe), f"{P} image {img} is 256x224 x{k}, inside safe area")
    ok(img[0] - safe[0] == safe[0] + safe[2] - img[0] - img[2], f"{P} image horizontally centred")
    gp = lambda r: (img[0] + r[0] * k, img[1] + r[1] * k, r[2] * k, r[3] * k)
    want = {"no-touch-box": BOX}
    if g.get("data-context") == "battle":
        # SL 09:34 (decisions log; Pass 11 §4/§6): battle boxes carry NO portrait. Portrait dialogue is field-only.
        por = [n for n in reg if n in ("no-touch-portrait_window", "no-touch-portrait_art", "no-touch-tag")]
        ok(not por and g.get("data-box-portrait") == "0", f"{P} battle: no portrait window/art/tag, box carries no portrait {por}")
        bl = [x for x in (g.get("data-box-lines") or "").split("|") if x]
        ok(len(bl) <= 3 and all(len(x) <= 28 for x in bl), f"{P} battle text box (if up) <= 3 lines x 28 chars (Pass 11 §4)")
        # SL 09:38 scope: only SYSTEM tutorial boxes use the modal 28x3 box in battle; character speech goes in the message box
        if bl:
            ok(g.get("data-box-tag") == "SYSTEM", f"{P} battle 28x3 box is SYSTEM only (speech -> message box), tag {g.get('data-box-tag')!r}")
        if mode != "gameover":
            ml = (g.get("data-msg-lines") or "").split("|")
            ok(len(ml) == 2 and all(1 <= len(x) <= 16 for x in ml) and ml[0] == ml[0].upper(),
               f"{P} G-04 message box: speaker/actor on line 1 + line 2, each <= 16 chars {ml}")
            ok(not g.get("data-msg-overflow"), f"{P} G-04 message box: no overflow copy (speaker line 1 + <= 16 chars line 2, SL 09:38)")
    else:
        want.update({"no-touch-portrait_window": PORTRAIT_WIN, "no-touch-portrait_art": PORTRAIT_ART, "no-touch-tag": TAG})
    for n, gv in want.items():
        ok(n in reg and R(reg[n].get("data-game")) == gv and R(reg[n].get("data-px")) == gp(gv), f"{P} {n} == Pass 11 §4 {gv}")
    for i, xy in enumerate(PARTY_XY):
        n = f"sprite-party-{i}"
        ok(n in reg and R(reg[n].get("data-game")) == (xy[0], xy[1], 24, 32), f"{P} {n} at R3 position {xy} 24x32")
    comps = [n for n in reg if n.startswith("sprite-comp-")]
    ok(len(comps) == 4, f"{P} 4 companion sprites drawn")
    for i, n in enumerate(sorted(comps)):
        cg = R(reg[n].get("data-game")); og = R(reg[f"sprite-party-{i}"].get("data-game"))
        ok(cg[0] == COMP_X and cg[2] == 16 and cg[0] - (og[0] + og[2]) == 4 and cg[0] + cg[2] <= BASE[0],
           f"{P} {n} at x {cg[0]} (C1: x 236, 4 px gap, ends x {cg[0]+cg[2]-1} <= 255)")
    if mode != "gameover":
        ok("no-touch-msgbox" in reg and R(reg["no-touch-msgbox"].get("data-game")) == MSG_BOX
           and R(reg["no-touch-msgbox"].get("data-px")) == gp(MSG_BOX), f"{P} G-04 message box == {MSG_BOX}")
    for n in sorted(x for x in reg if x.startswith("sprite-enemy-")):
        eg = R(reg[n].get("data-game"))
        ok(eg[1] >= ENEMY_MIN_Y and eg[0] + eg[2] <= ENEMY_MAX_X and eg[0] % 16 == 0 and eg[1] % 16 == 0 and eg[1] + eg[3] <= BOX[1]
           and not inter(eg, MSG_BOX), f"{P} {n} {eg}: y >= 48, left of x 160, 16 px grid, clear of message box + text box (G-04)")
        if eg[2] >= 64:
            ok(eg == WARDEN_RECT, f"{P} {n} boss frame at {WARDEN_RECT} (Warden, ruling 7)")
    notouch = {n: R(el.get("data-px")) for n, el in reg.items() if n.startswith("no-touch-")}
    T_ = []
    for el in g.iter():
        if el.get("data-target"):
            T_.append(dict(text=el.get("data-text"), fn=float(el.get("data-font-n") or 0), gpx=el.get("data-glyph-px"), fsrc=el.get("data-font-src"), ffil=el.get("data-font-filter"), id=el.get("data-target"), kind=el.get("data-kind"), st=el.get("data-state"), mn=int(el.get("data-min")),
                           r=R(el.get("data-px")), game=R(el.get("data-game")) if el.get("data-game") else None,
                           spr=R(el.get("data-sprite")) if el.get("data-sprite") else None))
    ids = [t["id"] for t in T_]
    ok(len(ids) == len(set(ids)), f"{P} target ids unique ({len(ids)})")
    if not touch:
        ok(len(T_) == 0, f"{P} touch UI off: no touch targets drawn (PC default)")
        return
    adv = [t for t in T_ if t["kind"] == "advance"]; real = [t for t in T_ if t["kind"] != "advance"]
    if mode == "gameover":   # G-02 (decisions log 09:02 / 09:15): rows 1-2 of the column, 4.0 s gate, no tap-anywhere
        ok(not adv, f"{P} G-02 game over: no tap-anywhere region")
        ok([t["id"] for t in real] == ["go_wake", "go_load"], f"{P} G-02 game over: only WAKE AT CHECKPOINT + LOAD SAVE targets")
        if len(real) == 2:
            a, b = real
            top = safe[1] + (safe[3] - COL_PT * S) // 2
            lb = (safe[0], img[0]); rb = (img[0] + img[2], safe[0] + safe[2]); side = rb if hand == "right" else lb
            cw = side[1] - side[0] - GAP_PT * S
            ok(a["r"][1] == top and b["r"][1] == top + (ROW_PT + GAP_PT) * S, f"{P} G-02 rows 1 and 2 of the column (y {a['r'][1]}, {b['r'][1]}), 8 pt gap")
            ok(all(t["r"][3] == ROW_PT * S and t["r"][2] == cw and side[0] <= t["r"][0] and t["r"][0] + t["r"][2] <= side[1] for t in real),
               f"{P} G-02 rows {cw/S:.2f}x56 pt in the thumb bar (same as battle command rows)")
            ok(all(t["r"][2] >= MIN_PT * S for t in real), f"{P} G-02 rows >= 44 pt wide")
            if g.get("data-gate") == "before":
                ok(all(t["st"] == "inert" for t in real), f"{P} G-02 both rows inactive before the 4.0 s gate")
            else:
                ok(g.get("data-gate") == "after" and a["st"] == "highlighted" and b["st"] == "enabled",
                   f"{P} G-02 after the gate: row 1 highlighted (CONFIRM), row 2 tap = move highlight")
        return
    if mode == "modal":
        ok(len(adv) == 1 and adv[0]["r"] == safe, f"{P} R4 modal: one tap-anywhere advance region == safe area")
        ok(all(t["st"] == "inert" for t in real), f"{P} R4 modal: every command/target inert while the box is up")
    else:
        ok(not adv, f"{P} no advance region outside modal state")
        ok(not any(t["st"] == "inert" for t in real), f"{P} no inert targets outside modal state")
    for t in real:
        w, h = t["r"][2] / S, t["r"][3] / S; tid = t["id"]
        ok(w >= MIN_PT and h >= MIN_PT, f"{P} {tid} {w:.2f}x{h:.2f} pt >= 44x44")
        ok(h >= t["mn"] and (t["mn"] != ROW_PT or w >= ROW_PT), f"{P} {tid} meets its row minimum {t['mn']} pt")
        ok(inside(t["r"], safe), f"{P} {tid} inside safe area (no inset)")
        if t["kind"] == "primary":
            ok(not inter(t["r"], img), f"{P} {tid} primary not over the game image")
        else:
            ok(inside(t["r"], img), f"{P} {tid} secondary inside the image")
            for n, nr in notouch.items():
                ok(not inter(t["r"], nr), f"{P} {tid} clear of {n}")
            ok(t["game"] is not None and gp(t["game"]) == t["r"], f"{P} {tid} game-px rect matches device px")
            ok(t["spr"] is not None and inside(t["spr"], t["game"]), f"{P} {tid} padded rect contains its sprite")
            if t["spr"] is not None and t["spr"][2] >= 64:
                ok(t["game"] == t["spr"], f"{P} {tid} QC-002 boss target = full frame {t['spr']}, no padding")
            if tid.startswith("img_enemy_"):
                ok(mode == "target", f"{P} {tid} enemy tap target live only in the target step (QC-002)")
    for a, b in itertools.combinations(real, 2):
        d = dist(a["r"], b["r"]) / S
        ok(d >= GAP_PT - 1e-9, f"{P} gap {a['id']}<->{b['id']} = {d:.2f} pt >= 8")
    prim = [t for t in real if t["kind"] == "primary"]
    a03 = {t["id"]: t for t in prim if t["id"].startswith("a03_")}
    rows = sorted([t["r"] for t in prim if t["mn"] == ROW_PT and not t["id"].startswith("a03_")], key=lambda r: r[1])
    foot = sorted([t["r"] for t in prim if t["id"].startswith("foot_")], key=lambda r: r[0])
    ok(len(foot) == 3 and len({r[1] for r in foot}) == 1, f"{P} footer row = PAGE_L, PAGE_R, BACK on one line")
    ok(1 <= len(rows) <= 5, f"{P} 1-5 list rows ({len(rows)})")
    lb = (safe[0], img[0]); rb = (img[0] + img[2], safe[0] + safe[2])
    side = rb if hand == "right" else lb; other = lb if hand == "right" else rb
    within = lambda r, bar: bar[0] <= r[0] and r[0] + r[2] <= bar[1]
    ok(all(within(r, side) for r in rows), f"{P} rows inside the {hand} side bar")
    # row slots: rows sit on the 56+8 pitch from the first slot
    pitch = (ROW_PT + GAP_PT) * S
    if fb:
        ok(all(within(r, other) for r in foot), f"{P} R1 fallback: footer in the opposite ({'left' if hand=='right' else 'right'}) bar")
        top = foot[0][1] + foot[0][3] - ROWS_ONLY_PT * S       # rows block is bottom-aligned with the footer
        ok(all((r[1] - top) % pitch == 0 and r[1] >= top for r in rows), f"{P} R1 fallback: rows on the 56/8 pt pitch")
        ok(ROWS_ONLY_PT * S <= safe[3] and top >= safe[1] and foot[0][1] + foot[0][3] <= safe[1] + safe[3],
           f"{P} R1 fallback: 312 pt rows block fits live safe height {safe[3]/S:.0f} pt")
        if COL_PT * S <= safe[3]: warn(f"{P} R1 fallback drawn although 364 pt would fit {safe[3]/S:.0f} pt")
    else:
        ok(all(within(r, side) for r in foot), f"{P} footer in the same bar as the rows")
        top = foot[0][1] + foot[0][3] - COL_PT * S
        ok(all((r[1] - top) % pitch == 0 and r[1] >= top for r in rows), f"{P} rows on the 56/8 pt pitch above the footer")
        ok(foot[0][1] - (top + 4 * pitch + ROW_PT * S) == GAP_PT * S, f"{P} 8 pt gap row 5 -> footer")
        ok(COL_PT * S <= safe[3] and top >= safe[1], f"{P} 364 pt column fits live safe height {safe[3]/S:.0f} pt (slack {safe[3]/S-COL_PT:.0f})")
    # A-03 (LOCKED, Pass 11 §6 / §7): REPEAT >= 56 pt, SPEED >= 44 pt, opposite bar (swaps with hand);
    # REPEAT greyed on round 1, after a party change, and outside command entry; in REVIEW it is the
    # highlighted confirm (2nd tap runs the round).
    ok(set(a03) == {"a03_repeat", "a03_speed"}, f"{P} A-03 REPEAT + SPEED present")
    if set(a03) == {"a03_repeat", "a03_speed"}:
        ok(a03["a03_repeat"]["mn"] == ROW_PT and a03["a03_speed"]["mn"] == FOOTER_PT, f"{P} A-03 REPEAT min 56, SPEED min 44")
        ok(all(within(t["r"], other) for t in a03.values()), f"{P} A-03 targets in the opposite bar")
        if mode not in ("command", "modal", "review"):
            ok(a03["a03_repeat"]["st"] == "disabled", f"{P} A-03 REPEAT disabled outside command entry")
        if mode != "modal" and (g.get("data-round") == "1" or g.get("data-party-changed") == "1"):
            ok(mode != "review" and a03["a03_repeat"]["st"] == "disabled", f"{P} A-03 REPEAT greyed on round 1 / after party change")
        if mode == "review":
            ok(a03["a03_repeat"]["st"] == "highlighted", f"{P} A-03 review: REPEAT is the highlighted confirm")
            ok(a03["a03_speed"]["st"] == "enabled", f"{P} A-03 review: SPEED live")
    if mode == "review":
        rv = [t for t in prim if t["id"].startswith("rv_")]
        ok(1 <= len(rv) <= 4, f"{P} A-03 review: one row per party member ({len(rv)})")
        ok(not any(t["id"].startswith(("cmd_", "tgt_row_")) for t in prim), f"{P} A-03 review: no command/enemy rows")
        ok(any(t["id"] == "foot_back" and t["st"] == "enabled" for t in prim), f"{P} A-03 review: BACK live (cancel review)")
    gap_img = min(abs(r[0] - img[0] - img[2]) if r[0] >= img[0] + img[2] else abs(img[0] - r[0] - r[2]) for r in rows + foot + [t['r'] for t in a03.values()])
    ok(gap_img / S >= GAP_PT, f"{P} side-bar-to-image gap {gap_img/S:.2f} pt >= 8")
    if plat == "pc" and touch:   # 240 DIP column cap, LOCKED (decisions log)
        colw = [t["r"][2] for t in prim if t["r"][2] >= 56 * S]
        ok(bool(colw) and max(colw) <= 240 * S, f"{P} PC touch column width {max(colw) if colw else 0} px <= 240 DIP (LOCKED cap)")
    # C2 row strings + fit of the 8x8 font in the native side bar
    for t in prim:
        if t["id"].startswith(("spl_", "itm_")):
            tx = t["text"] or ""
            if t["id"].startswith("spl_"):
                m = SPELL_RE.match(tx); ok(bool(m) and len(tx) == 12 and int(tx[9]) <= int(tx[11]), f"{P} {t['id']} C2 spell row {tx!r}")
            else:
                if tx.split(":")[0].strip() in FIELD_ONLY:
                    ok(t["st"] == "disabled", f"{P} {t['id']} field-only {tx.split(':')[0].strip()} greyed in battle (C3)")
                ok(bool(ITEM_RE.match(tx)) and len(tx) == 11 and 0 <= int(tx[9:]) <= 99, f"{P} {t['id']} C2 item row {tx!r} (count <= 99)")
            n = t["fn"]; pad = TEXT_PAD_PT * S
            # F1 (LOCKED): whole-number scale of the one x1 sheet, nearest-neighbour, glyph edges on whole device px
            ok(n == int(n) and n >= 1, f"{P} {t['id']} F1 font scale x{n:g} is a whole number")
            want = EXPECT_FONT_N.get(g.get("data-device"))
            if want: ok(n == want, f"{P} {t['id']} F1 font scale x{n:g} = x{want} for {g.get('data-device')}")
            ok(t["fsrc"] == "menu8x8@1x" and t["ffil"] == "nearest", f"{P} {t['id']} F1 font from the x1 sheet, nearest ({t['fsrc']}, {t['ffil']})")
            gp = [float(v) for v in (t["gpx"] or "nan,nan").split(",")]
            whole = all(v == int(v) for v in gp if v == v) and all(v == v for v in gp)
            ok(whole and abs(n * FONT_PX - round(n * FONT_PX)) < 1e-9, f"{P} {t['id']} F1 glyph origin {t['gpx']} on whole device px (@{S}x), cell {n*FONT_PX:g} px")
            if whole:
                r = t["r"]; g_in = (gp[0] >= r[0] + pad and gp[1] >= r[1] and gp[0] + len(tx) * FONT_PX * n <= r[0] + r[2] - pad
                                      and gp[1] + FONT_PX * n <= r[1] + r[3])
                ok(g_in, f"{P} {t['id']} glyph run inside the row with 8 pt padding")
            n = int(n) if n == int(n) else n
            fits_w = len(tx) * FONT_PX * n <= t["r"][2] - 2 * pad; fits_h = FONT_PX * n <= t["r"][3] - 2 * pad
            larger = (len(tx) * FONT_PX * (n + 1) <= t["r"][2] - 2 * pad) and (FONT_PX * (n + 1) <= t["r"][3] - 2 * pad)
            ok(n >= 2 and fits_w and fits_h and not larger, f"{P} {t['id']} text x{n} fits row ({len(tx)*FONT_PX*n} px in {t['r'][2]-2*pad} px), largest integer")
            worst = (12 * FONT_PX * n <= t["r"][2] - 2 * pad)
            ok(worst, f"{P} {t['id']} worst-case 12-char row fits at x{n}")
    if g.get("data-scripted") == "1" and mode == "command":
        ok(any(t["id"] == "cmd_run" and t["st"] == "disabled" for t in real), f"{P} scripted fight: RUN greyed in place (C4)")
    if mode == "command":
        ok(len(rows) == 5, f"{P} command mode: 5 rows FIGHT/SPELL/CALL/ITEM/RUN")
        boss = any(el.get("data-region", "").startswith("sprite-enemy") and R(el.get("data-game"))[2] >= 64 for el in g.iter())
        if boss:
            ok(any(t["id"] == "cmd_run" and t["st"] == "disabled" for t in real), f"{P} boss on screen: RUN disabled (Pass 12 §2 RUN% 0)")
    if mode == "party":
        ok(any(t["id"].startswith("img_party_") for t in real), f"{P} R3: party sprites are secondary targets")
        ok(not any(t["id"].startswith("tgt_row_") for t in real), f"{P} R3: no enemy rows in party-target mode")
    if mode == "target":
        ok(sum(t["st"] == "highlighted" for t in prim) == 1, f"{P} Q1: exactly one highlighted row (default target)")
    hi = [t["id"] for t in real if t["st"] == "highlighted"]
    if mode == "playback":
        ok(all(t["st"] == "disabled" for t in prim if t["id"].startswith("cmd_")) and a03.get("a03_repeat", {}).get("st") == "disabled",
           f"{P} playback: commands + REPEAT not live while a message is on screen")
    elif mode != "modal": ok(len(hi) >= 1, f"{P} highlighted target present {hi}")


for fn in files:
    if fn.endswith(".json"):
        check_input_map(fn); continue
    root = ET.parse(fn).getroot()
    panels = [g for g in root.iter(SVGNS + "g") if g.get("data-panel")]
    ok(len(panels) >= 1, f"[{os.path.basename(fn)}] has panels ({len(panels)})")
    for g in panels: check_panel(os.path.basename(fn), g)

print("\n-- inset scenarios, iPhone 15/16 (WARN = device risk, not a sheet failure) --")
for name, (t, b) in {"Apple iOS 17/18 0/21 (sheets)": (0, 21), "iOS 26 reported 20/20": (20, 20), "iOS 26 worst 20/21": (20, 21)}.items():
    sh = 393 - t - b
    msg = f"{name}: safe height {sh} pt; 364 pt column {'fits' if sh >= COL_PT else 'DOES NOT FIT -> R1 fallback (312 pt rows)'}; fallback fits: {sh >= ROWS_ONLY_PT}"
    if sh >= COL_PT: print("OK  ", msg)
    else: warn(msg)
print(f"\nRESULT: {passes} passed, {fails} failed, {warns} warnings, {len(files)} files")
sys.exit(1 if fails else 0)
