#!/usr/bin/env python3
"""Self-test for check_layout.py (stdlib only): the clean sheets must pass (exit 0) and each
deliberate corruption must fail (exit 1). Run in CI next to check_layout.py."""
import glob, os, re, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__))
chk = os.path.join(here, "check_layout.py")
L = os.path.join(here, "..", "layouts", "iphone15-landscape-battle.svg")
M = os.path.join(here, "..", "screens", "battle-modal-box.svg")
TG = os.path.join(here, "..", "screens", "battle-targeting.svg")
RB = os.path.join(here, "..", "screens", "battle-run-blocked.svg")
run = lambda f: subprocess.run([sys.executable, chk, "-q", f], capture_output=True, text=True)
cases = [
    ("footer button shrunk + pushed over image", L, r'(data-target="foot_back"[^>]*?data-px=")2206,972,172,132', r'\g<1>1780,972,120,120'),
    ("R1 fallback footer put back in the rows bar", L, r'(data-target="foot_page_l"[^>]*?data-px=")177,924,172,132', r'\g<1>1814,924,172,132'),
    ("R1 fallback insets claim top 0", L, r'(data-panel="E"[^>]*?data-insets=")59,59,20,21', r'\g<1>59,59,0,21'),
    ("party sprite moved off the R3 position", TG, r'(data-region="sprite-party-1" data-game=")208,48,24,32', r'\g<1>208,44,24,32'),
    ("R4: command left enabled while a box is up", M, r'(data-target="cmd_fight" data-kind="primary" data-state=")inert', r'\g<1>enabled'),
    ("RUN enabled against the boss", RB, r'(data-target="cmd_run" data-kind="primary" data-state=")disabled', r'\g<1>enabled'),
    ("A-03 SPEED shrunk to 40 pt", L, r'(data-target="a03_speed"[^>]*?data-px="\d+,\d+,\d+,)132', r'\g<1>120'),
    ("A-03 REPEAT moved into the rows bar", L, r'(data-target="a03_repeat"[^>]*?data-px=")177,', r'\g<1>1814,'),
    ("A-03 REPEAT live on round 1", os.path.join(here, "..", "screens", "battle-repeat-speed.svg"),
     r'(data-panel="D".*?data-target="a03_repeat" data-kind="primary" data-state=")disabled', r'\g<1>enabled'),
    ("A-03 REPEAT live after a party change", os.path.join(here, "..", "screens", "battle-repeat-speed.svg"),
     r'(data-panel="E".*?data-target="a03_repeat" data-kind="primary" data-state=")disabled', r'\g<1>enabled'),
    ("A-03 review without a confirm", os.path.join(here, "..", "screens", "battle-repeat-speed.svg"),
     r'(data-panel="B".*?data-target="a03_repeat" data-kind="primary" data-state=")highlighted', r'\g<1>enabled'),
    ("C1 companion back at x 232", TG, r'(data-region="sprite-comp-0" data-game=")236,', r'\g<1>232,'),
    ("C1 companion at old x 228", L, r'(data-region="sprite-comp-2" data-game=")236,', r'\g<1>228,'),
    ("C2 spell row in old placeholder format", os.path.join(here, "..", "screens", "battle-spell.svg"),
     r'data-text="STONE    2/2"', 'data-text="Lv1 2/2"'),
    ("C2 item count over the 99 cap", os.path.join(here, "..", "screens", "battle-item.svg"),
     r'data-text="DRAUGHT :99"', 'data-text="DRAUGHT:100"'),
    ("C2 font scale too big for the row", os.path.join(here, "..", "screens", "battle-spell.svg"),
     r'(data-text="BRACE    2/2" data-font-n=")5', r'\g<1>6'),
    ("C3 field-only BEDROLL live in battle", os.path.join(here, "..", "screens", "battle-item.svg"),
     r'(data-target="itm_5" data-kind="primary" data-state=")disabled', r'\g<1>enabled'),
    ("C4 RUN live in a scripted fight", os.path.join(here, "..", "screens", "battle-modal-box.svg"),
     r'(data-panel="D".*?data-target="cmd_run" data-kind="primary" data-state=")disabled', r'\g<1>enabled'),
    ("PC touch column wider than the 240 DIP cap", os.path.join(here, "..", "layouts", "windows-1080p-landscape-battle.svg"),
     r'(data-panel="B".*?data-target="cmd_fight" data-kind="primary" data-state="[a-z]+" data-min="56" data-px="[0-9]+,[0-9]+,)240,', r'\g<1>248,'),
    ("F1 non-integer font scale", os.path.join(here, "..", "screens", "battle-spell.svg"),
     r'(data-text="STONE    2/2" data-font-n=")5"', r'\g<1>4.5"'),
    ("F1 fractional glyph origin", os.path.join(here, "..", "screens", "battle-item.svg"),
     r'(data-text="DRAUGHT : 2" data-font-n="5" data-glyph-px="\d+,)(\d+)"', r'\g<1>\g<2>.5"'),
    ("F1 hi-res redraw instead of the x1 sheet", os.path.join(here, "..", "screens", "battle-item.svg"),
     r'data-font-src="menu8x8@1x"', 'data-font-src="menu8x8@3x"'),
    ("K1 paging back on A/S", os.path.join(here, "..", "spec", "input-map.json"),
     r'("PAGE_L": \{\s*"keys": \[\s*)"Q"', r'\g<1>"A"'),
    ("P1 MENU on the Xbox X (left) button", os.path.join(here, "..", "spec", "input-map.json"),
     r'"pad_godot": "JOY_BUTTON_Y"', '"pad_godot": "JOY_BUTTON_X"'),
    ("G-04 enemy slot back at y 16 (above the message box line)", TG,
     r'data-region="sprite-enemy-0" data-game="16,48,32,32"', 'data-region="sprite-enemy-0" data-game="16,16,32,32"'),
    ("G-04 message box moved to the old bottom proposal", TG, r'(data-region="no-touch-msgbox" data-game=")8,8,144,32', r'\g<1>8,176,144,40'),
    ("QC-002 Warden target padded", TG,
     r'(data-target="img_enemy_0" data-kind="secondary" data-state="highlighted" data-min="44" data-px="958,366,256,256" data-game=")48,64,64,64',
     r'\g<1>46,62,68,68'),
    ("G-02 game-over row live before the 4.0 s gate", os.path.join(here, "..", "screens", "battle-game-over.svg"),
     r'(data-target="go_wake" data-kind="primary" data-state=")inert', r'\g<1>highlighted'),
    ("G-02 LOAD SAVE moved to row 3", os.path.join(here, "..", "screens", "battle-game-over.svg"),
     r'(data-panel="B".*?data-target="go_load"[^>]*?data-px="\d+,)(\d+)', lambda m: m.group(1) + str(int(m.group(2)) + 192)),
    ("battle box carrying a portrait (SL 09:34)", M, r'(data-panel="A"[^>]*?data-box-portrait=")0', r'\g<1>1'),
    ("portrait window drawn in battle", M, r'data-region="no-touch-prompt"', 'data-region="no-touch-portrait_window"'),
    ("G-04 message line over 16 chars", RB, r'data-msg-lines="OTTILIE\|Hit the silence!"', 'data-msg-lines="OTTILIE|Hit between the tolls!"'),
    ("speech overflowing to a 3rd message line", RB, r'(data-msg-lines="OTTILIE\|Hit the silence!" data-msg-overflow=")"', r'\g<1>the tolls!"'),
    ("character speech in the battle 28x3 box (TOBIN)", M, r'(data-panel="B"[^>]*?data-box-tag=")SYSTEM', r'\g<1>TOBIN'),
    ("row height 54 pt", L, r'(data-target="cmd_spell"[^>]*?data-px="\d+,\d+,\d+,)168', r'\g<1>162'),
]
bad = 0
for f in sorted(glob.glob(os.path.join(here, "..", "layouts", "*.svg")) + glob.glob(os.path.join(here, "..", "screens", "*.svg"))) + [os.path.join(here, "..", "spec", "input-map.json")]:
    r = run(f)
    if r.returncode != 0: bad += 1; print("FAIL clean sheet fails:", os.path.basename(f)); print(r.stdout[-800:])
print("clean sheets:", "all exit 0" if not bad else f"{bad} failed")
for name, f, pat, rep in cases:
    src = open(f).read(); mut, n = re.subn(pat, rep, src, count=1, flags=re.S)
    if n != 1: bad += 1; print(f"FAIL mutation '{name}' did not apply"); continue
    with tempfile.NamedTemporaryFile("w", suffix=os.path.splitext(f)[1], delete=False) as t: t.write(mut)
    r = run(t.name); os.unlink(t.name)
    nf = len([l for l in r.stdout.splitlines() if l.startswith("FAIL")])
    good = r.returncode == 1 and nf > 0
    bad += not good
    print(("PASS" if good else "FAIL"), f"mutation '{name}': exit {r.returncode}, {nf} FAIL lines")
print("SELFTEST:", "OK" if not bad else f"{bad} problems")
sys.exit(1 if bad else 0)
