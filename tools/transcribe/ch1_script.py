#!/usr/bin/env python3
"""Transcribe the LOCKED Ch 1 script (bible Pass 7 §7 Ch 1 + §5 Scene A) into
data/text/strings_en.csv and data/text/whispers_en.csv. Text is copied verbatim:
never edited. Re-run only when the SL changes the locked text (polish edits).
Usage: tools/transcribe/ch1_script.py /workspace/jrpg/game-bible.md
"""
import csv, re, sys

BIBLE = sys.argv[1] if len(sys.argv) > 1 else "/workspace/jrpg/game-bible.md"
L = open(BIBLE, encoding="utf-8").read().split("\n")  # L[i] is line i+1

def find(text, start=1, end=None):
    end = end or len(L)
    for i in range(start - 1, end):
        if text in L[i]:
            return i + 1
    raise SystemExit("not found: %r" % text)

HDR = re.compile(r"^\[(.+?)\]\s*$")

def parse_block(first, last):
    """Parse code-block lines [first, last] (1-based, inclusive) into box dicts."""
    boxes, cur, n = [], None, first
    def close():
        nonlocal cur
        if cur:
            boxes.append(cur); cur = None
    for n in range(first, last + 1):
        s = L[n - 1]
        if s.strip() in ("```", ""):
            close(); continue
        if s.strip() == "(hold)":
            close(); boxes.append({"hold": True, "line0": n, "line1": n, "lines": []}); continue
        if s.startswith("—") or s.startswith("  "):
            close(); boxes.append({"stage": True, "line0": n, "line1": n}); continue
        m = HDR.match(s)
        if m:
            close()
            parts = [p.strip() for p in m.group(1).split("·")]
            cur = {"speaker": parts[0], "portrait": parts[1], "border": parts[2],
                   "flags": parts[3:], "line0": n, "line1": n, "lines": []}
            continue
        if cur is None:
            raise SystemExit("text outside a box at L%d: %r" % (n, s))
        cur["lines"].append(s); cur["line1"] = n
    close()
    return boxes

def block_after(heading_text, start):
    h = find(heading_text, start)
    a = find("```", h + 1)
    b = find("```", a + 1)
    return a, b

rows = []
def emit(scene, boxes, beat_mode="speaker", key_prefix=None, start_beat=1, sec="§7"):
    """beat_mode: 'speaker' = stage directions break beats; 'each' = every box its own beat;
    'npc' = a speaker change also breaks the beat (separate NPC conversations)."""
    beat, prev_spk, idx = start_beat, None, 0
    for b in boxes:
        if b.get("stage"):
            beat += 1; prev_spk = None; continue
        idx += 1
        if b.get("hold"):
            spk, portrait, border, inp, mode, speed, text = "", "0", "white", "any", "hold", "default", ""
        else:
            if beat_mode == "each" and idx > 1:
                beat += 1
            if beat_mode == "npc" and prev_spk is not None and b["speaker"] != prev_spk:
                beat += 1
            prev_spk = b["speaker"]
            spk = "" if b["speaker"] == "—" else b["speaker"]
            portrait = "1" if b["portrait"] == "portrait" else "0"
            border = "broken" if b["border"] == "BROKEN" else "white"
            inp = "touch" if "touch" in b["flags"] else ("press" if "press" in b["flags"] else "any")
            text = "\\n".join(b["lines"])
            mode = "auto" if "auto" in b["flags"] else ("choice" if "YES / NO" in text else "normal")
            # Oru: broken border, no name, always Slow (Pass 7 §4 L677-680). Whispers auto-dismiss.
            speed = "slow" if border == "broken" and mode != "auto" else "default"
        ref = "L%d" % b["line0"] if b["line0"] == b["line1"] else "L%d-%d" % (b["line0"], b["line1"])
        rows.append({"key": "%s_%02d" % (key_prefix or scene.upper(), idx), "scene": scene,
                     "beat": "%s_%d" % (scene, beat), "speaker": spk, "portrait": portrait,
                     "border": border, "input": inp, "mode": mode, "speed": speed,
                     "text": text, "status": "BIBLE", "source": "Pass7 %s (hint %s)" % (sec, ref)})

# --- Scene A (Pass 7 §5), split where it plays (Pass 7 §7 notes) -------------------
sa0 = find("#### Scene A: Ch 1")
a, b = find("```", sa0), find("```", find("```", sa0) + 1)
scene_a = parse_block(a + 1, b - 1)
def sa_slice(first_text, last_text):
    f = find(first_text, a, b); l = find(last_text, f, b)
    return [x for x in scene_a if f <= x["line0"] <= l]

# --- Ch 1 full script (Pass 7 §7) ---------------------------------------------------
c0 = find("#### Ch 1 — The Escort (Kesh)")
c1 = find("#### Ch 2 — Bounty (Kesh)")

def blk(heading, start=c0):
    x, y = block_after(heading, start)
    return parse_block(x + 1, y - 1)

emit("ch1_naming", blk("**1. Title → naming screen**"))
emit("ch1_road", blk("**2. Caravan road (Kesh Expanse"))
emit("ch1_road_scene_a", sa_slice("[TOBIN · portrait · white]", "These do. Don't ask."), key_prefix="CH1_SCENE_A_OPEN", sec="§5")
emit("ch1_hollin", blk("**Hollin tell**"))
emit("ch1_tutorial", blk("**3. Battle tutorial**"))
emit("ch1_tutorial_ko", blk("*After the first enemy KO:*"))
emit("ch1_tamar", blk("**4. Tamar by day**"), beat_mode="npc")
emit("ch1_stall", blk("**Tamar stall** (DRAUGHT"), beat_mode="each")
# A-01 well by day (Ch 1 only): first drink shows both boxes, later drinks the second only.
emit("ch1_well", blk("**The Tamar well by day**"), beat_mode="each")
emit("ch1_cistern_job", blk("**The cistern job**"))
emit("ch1_cistern", blk("**5. Tamar well-cistern**"))
emit("ch1_cistern_last", blk("*Last room: the bell rings overhead"))
emit("ch1_dusk_scene_a", sa_slice("— Tamar at dusk.", "Not to watch."), key_prefix="CH1_SCENE_A_DUSK", sec="§5")
# 6. Warden: the GIRL top-up box shows only below the 60% floor (A-01), so it is its own beat.
emit("ch1_warden_pre", blk("**6. Bell Warden**"), beat_mode="npc")
emit("ch1_warden_tell", blk("*The SYSTEM box is the pre-boss checkpoint box"))
emit("ch1_warden_after", blk("*After the Warden falls:*"))
emit("ch1_warden_scene_a", sa_slice("[ORRIN · portrait · white]", "Go. Don't look back."), key_prefix="CH1_SCENE_A_AFTER", sec="§5")
emit("ch1_contract", blk("**7. Contract break**"))
emit("ch1_shrine_scene_a", sa_slice("— Night. A broken roadside shrine. —", "...the well's so cold..."), key_prefix="CH1_SCENE_A_SHRINE", sec="§5")
emit("ch1_first_save", blk("**First save at the shrine:**"))
emit("ch1_first_quit", blk("*First quit, on mobile only:*"))
emit("ch1_end", blk("**9. Chapter end**"))

# Wipe prompt labels (Pass 11 §5)
w = find("A wipe offers **WAKE AT CHECKPOINT** or **LOAD SAVE**")
for k, t in (("SYS_WIPE_WAKE_AT_CHECKPOINT", "WAKE AT CHECKPOINT"), ("SYS_WIPE_LOAD_SAVE", "LOAD SAVE")):
    rows.append({"key": k, "scene": "ui", "beat": "ui_wipe", "speaker": "", "portrait": "0", "border": "white",
                 "input": "any", "mode": "label", "speed": "default", "text": t, "status": "BIBLE", "source": "Pass11 §5 (hint L%d)" % w})

cols = ["key", "scene", "beat", "speaker", "portrait", "border", "input", "mode", "speed", "text", "status", "source"]
with open("data/text/strings_en.csv", "w", newline="", encoding="utf-8") as f:
    wr = csv.DictWriter(f, fieldnames=cols, lineterminator="\n"); wr.writeheader(); wr.writerows(rows)

# --- Kesh whisper pool -------------------------------------------------------------
p = find("**Kesh whisper pool**", c0, c1)
wrows = []
for i in range(1, 9):
    n = find("%d. `" % i, p, p + 10)
    t = re.search(r"`(.+)`", L[n - 1]).group(1)
    wrows.append({"key": "WHISPER_KESH_%d" % i, "region": "KESH", "phase": "pre_reveal",
                  "mimic": "1" if i == 8 else "0", "text": t, "status": "BIBLE", "source": "Pass7 §7 Kesh whisper pool (hint L%d L%d)" % (p, n)})
with open("data/text/whispers_en.csv", "w", newline="", encoding="utf-8") as f:
    wr = csv.DictWriter(f, fieldnames=["key", "region", "phase", "mimic", "text", "status", "source"], lineterminator="\n")
    wr.writeheader(); wr.writerows(wrows)
print("strings=%d whispers=%d" % (len(rows), len(wrows)))
