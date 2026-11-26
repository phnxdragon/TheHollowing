"""M1-07 battle layout model (single source of truth for the SVG, the spec and the check).
All device geometry is in device px (@3x); pt = px / 3. Game px -> device px = x4.
Mirrors the Code Lead's IntegerScaler + ThumbBarLayout math (src/display/) so the
sheet and the build agree. PLACEHOLDER positions for sprites are marked as such.
"""
from dataclasses import dataclass, field

S = 3                      # @3x
DEV_PX = (2556, 1179)      # iPhone 15/16 class (non-Pro), landscape
DEV_PT = (852, 393)
# Apple UIKit safeAreaInsets, iPhone 15/16 landscape, iOS 17/18 (simulator-measured,
# useyourloaf.com "iPhone 15 Screen Sizes"): top 0, bottom 21, left 59, right 59.
INSETS_PT = dict(left=59, right=59, top=0, bottom=21)
BASE = (256, 224)
ROW_PT, GAP_PT, FOOTER_PT, ROWS, MARGIN_PT, MIN_PT = 56, 8, 44, 5, 8, 44


def safe_px(insets=INSETS_PT, dev=DEV_PX, s=S):
    l, r, t, b = (insets[k] * s for k in ("left", "right", "top", "bottom"))
    return (l, t, dev[0] - l - r, dev[1] - t - b)


def scale_for(safe):
    return min(safe[2] // BASE[0], safe[3] // BASE[1])


def image_px(safe, k):
    w, h = BASE[0] * k, BASE[1] * k
    return (safe[0] + (safe[2] - w) // 2, safe[1] + (safe[3] - h) // 2, w, h)


@dataclass
class Target:
    id: str
    action: str            # abstract action / semantic
    kind: str              # primary (side bar) | secondary (in-image, padded)
    px: tuple              # x, y, w, h device px
    label: str
    min_pt: int = MIN_PT
    state: str = "enabled" # enabled | disabled | highlighted
    game: tuple = None     # game-px rect for in-image targets
    anchor: str = ""


@dataclass
class Panel:
    key: str
    title: str
    island: str            # 'left' | 'right'
    hand: str              # 'right' | 'left' (column side)
    mode: str              # 'command' | 'target'
    targets: list = field(default_factory=list)


def column(safe, img, hand):
    """ThumbBarLayout.compute equivalent. Returns (rows_px, footer_px, bar_px)."""
    if hand == "right":
        bar = (img[0] + img[2], safe[1], safe[0] + safe[2] - (img[0] + img[2]), safe[3])
    else:
        bar = (safe[0], safe[1], img[0] - safe[0], safe[3])
    m, gap = MARGIN_PT * S, GAP_PT * S
    h = (ROWS * ROW_PT + (ROWS - 1) * GAP_PT + GAP_PT + FOOTER_PT) * S
    w = bar[2] - m
    x = bar[0] + (m if hand == "right" else 0)
    y = bar[1] + (bar[3] - h) // 2
    rows = []
    for i in range(ROWS):
        rows.append((x, y, w, ROW_PT * S)); y += (ROW_PT + GAP_PT) * S
    fw = (w - 2 * gap) // 3
    foot = [(x + i * (fw + gap), y, fw, FOOTER_PT * S) for i in range(3)]
    return rows, foot, bar


# PLACEHOLDER battle scene (game px). Enemies left on the 16 px grid, party column right
# (Pass 11 §3). Positions are illustrative only; the SL/Pixel Art own the real layout.
# Enemies are kept (padded) out of the portrait window x 8-63, y 96-159 and the box (y >= 160).
ENEMIES = [("enemy_a", "ENEMY A", (16, 16, 32, 32)),
           ("enemy_b", "ENEMY B", (64, 48, 32, 32)),
           ("enemy_c", "ENEMY C", (80, 96, 32, 32))]
PARTY = [(f"P{i+1}", (200, 8 + 39 * i, 24, 32)) for i in range(4)]       # 24x32 battle party
COMPANIONS = [(f"c{i+1}", (228, 16 + 39 * i, 16, 16)) for i in range(4)]  # 16x16 beside owner
# Locked dialogue layout, Pass 11 §4 L3738-3747 (game px). No touch target may overlap these.
BOX = (8, 160, 240, 56)          # text box window (28x3)
TEXT_AREA = (16, 168, 224, 40)   # 28 chars x 3 lines
PROMPT = (232, 208, 8, 8)        # down-arrow prompt on bottom border
PORTRAIT_WIN = (8, 96, 56, 64)   # portrait window, on top of the box's top-left corner
PORTRAIT_ART = (16, 104, 40, 48) # 40x48 portrait art
TAG = (72, 160, 96, 8)           # speaker tag in box top border (x 72 with portrait; x 16 without), <=12 chars
NO_TOUCH_GAME = {"box": BOX, "portrait_window": PORTRAIT_WIN, "tag": TAG}
PAD_GPX = 2                # invisible padding per side on in-image targets -> 36x36 gpx = 48 pt


def g2px(img, k, r):
    return (img[0] + r[0] * k, img[1] + r[1] * k, r[2] * k, r[3] * k)


def build():
    safe = safe_px(); k = scale_for(safe); img = image_px(safe, k)
    panels = [
        Panel("A", "A  Command select (FIGHT highlighted) - island LEFT, right-hand column", "left", "right", "command"),
        Panel("B", "B  Target select after FIGHT - island LEFT, right-hand column", "left", "right", "target"),
        Panel("C", "C  Target select - island RIGHT (mirrored orientation), right-hand column", "right", "right", "target"),
        Panel("D", "D  Target select - LEFT-HAND column option (PROPOSAL geometry), island LEFT", "left", "left", "target"),
    ]
    for p in panels:
        rows, foot, bar = column(safe, img, p.hand)
        side = "safe.right" if p.hand == "right" else "safe.left"
        anc = f"{side} edge, centred on safe.centerY"
        if p.mode == "command":
            cmds = [("cmd_fight", "FIGHT", "highlighted"), ("cmd_spell", "SPELL", "enabled"),
                    ("cmd_call", "CALL", "disabled"), ("cmd_item", "ITEM", "enabled"),
                    ("cmd_run", "RUN", "enabled")]
            for i, (tid, lab, st) in enumerate(cmds):
                act = f"select row {i} (cursor) -> 2nd tap on highlighted = CONFIRM"
                if st == "disabled":
                    act = "none (greyed: no companion ready); tap = error sfx, no state change"
                p.targets.append(Target(tid, act, "primary", rows[i], lab, ROW_PT, st, anchor=anc))
            foot_state = ["disabled", "disabled", "enabled"]
        else:
            for i, (eid, lab, g) in enumerate(ENEMIES):
                st = "highlighted" if i == 0 else "enabled"
                p.targets.append(Target(f"tgt_row_{i}", f"target {lab}: tap = move cursor; tap highlighted = CONFIRM",
                                        "primary", rows[i], lab, ROW_PT, st, anchor=anc))
            foot_state = ["disabled", "disabled", "enabled"]
            for i, (eid, lab, g) in enumerate(ENEMIES):
                pg = (g[0] - PAD_GPX, g[1] - PAD_GPX, g[2] + 2 * PAD_GPX, g[3] + 2 * PAD_GPX)
                st = "highlighted" if i == 0 else "enabled"
                p.targets.append(Target(f"img_{eid}", f"same as tgt_row_{i} (secondary, padded)", "secondary",
                                        g2px(img, k, pg), lab, MIN_PT, st, game=pg, anchor="game image (x4), game-px rect"))
        for tid, lab, act, st, r in zip(["foot_page_l", "foot_page_r", "foot_back"], ["PAGE_L", "PAGE_R", "BACK"],
                                        ["PAGE_L", "PAGE_R", "CANCEL"], foot_state, foot):
            a = act + (" (greyed: list fits on one page)" if st == "disabled" else "")
            p.targets.append(Target(tid, a, "primary", r, lab, FOOTER_PT, st, anchor=anc))
        p.bar = bar
        p.empty_bar = (img[0] + img[2], safe[1], bar[2], safe[3]) if p.hand == "left" else (safe[0], safe[1], img[0] - safe[0], safe[3])
    return dict(safe=safe, k=k, img=img, panels=panels)


# Alternative inset sets for the risk check (WARN only, not the layout).
ALT_INSETS = {
    "Apple iOS17/18 (layout)": INSETS_PT,
    "Bible L3676 / CL test (bottom 20)": dict(left=59, right=59, top=0, bottom=20),
    "iOS 26 reported (top 20, bottom 20)": dict(left=59, right=59, top=20, bottom=20),
    "iOS 26 worst (top 20, bottom 21)": dict(left=59, right=59, top=20, bottom=21),
}


# Device sheet table (worked examples; runtime uses the live safe area).
# Insets: Apple UIKit landscape values, iOS 17/18 (useyourloaf.com / safearea tables).
DEVICES = [
    # name, px, scale(@), pt, insets L R T B
    ("iPhone 15/16 (non-Pro) - LEAD", (2556, 1179), 3, (852, 393), (59, 59, 0, 21)),
    ("iPhone 16 Pro", (2622, 1206), 3, (874, 402), (62, 62, 0, 21)),
    ("iPhone 14 / 13 (notch)", (2532, 1170), 3, (844, 390), (47, 47, 0, 21)),
    ("iPhone 11 (notch, @2x) - 60 fps FLOOR", (1792, 828), 2, (896, 414), (48, 48, 0, 21)),
]


def device_row(name, px, s, pt, ins):
    insd = dict(left=ins[0], right=ins[1], top=ins[2], bottom=ins[3])
    safe = safe_px(insd, px, s)
    k = scale_for(safe)
    img = image_px(safe, k)
    bar_px = img[0] - safe[0]
    col_w_pt = bar_px / s - MARGIN_PT
    foot_w_pt = ((bar_px - MARGIN_PT * s) - 2 * GAP_PT * s) // 3 / s
    col_h = ROWS * ROW_PT + (ROWS - 1) * GAP_PT + GAP_PT + FOOTER_PT
    fits_next = (BASE[0] * (k + 1) <= safe[2]) and (BASE[1] * (k + 1) <= safe[3])
    return dict(name=name, px=px, s=s, pt=pt, ins=ins, safe=safe, safe_pt=(safe[2] / s, safe[3] / s),
                k=k, img=img, img_pt=(img[2] / s, img[3] / s), bar_pt=bar_px / s, col_w_pt=col_w_pt,
                foot_w_pt=foot_w_pt, col_h=col_h, v_slack=safe[3] / s - col_h, next_fits=fits_next)
