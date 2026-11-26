#!/usr/bin/env python3
"""Set Godot OGG loop import params from a cue's .cue.json (M1-22/M1-23).

Usage: tools/audio/apply_cue_import.py assets/audio/music/M10/M10.cue.json [--check]
Every stem and alternate gets loop=true and loop_offset=<start_sample/sample_rate>.
Godot loops OGG at end of stream, so the cue's end_sample must equal the stem length
(checked with --check by tests/unit/test_audio_m10.gd at runtime too). Lead-in must be 0.
"""
import json, os, re, sys

def main() -> int:
    cue_path = sys.argv[1]
    check = "--check" in sys.argv
    cue = json.load(open(cue_path))
    if cue_path.endswith(".sfx.json"):
        return sfx(cue_path, cue, check)
    loop = cue["loop"]
    sr = cue["format"]["sample_rate"]
    if loop is None:
        return one_shot(cue_path, cue, check)
    if loop["lead_in_samples"] != 0:
        print("FAIL lead-in not supported (cue says %d)" % loop["lead_in_samples"]); return 1
    if loop["end_sample"] != loop["length_samples"]:
        print("FAIL loop end must be the stream end"); return 1
    offset = loop["start_sample"] / sr
    files = [s["file"] for s in cue["stems"]] + [a["file"] for a in cue.get("alternates", [])]
    bad = 0
    for f in files:
        p = os.path.join(os.path.dirname(cue_path), f + ".import")
        txt = open(p).read()
        want = re.sub(r"(?m)^loop=.*$", "loop=true", txt)
        want = re.sub(r"(?m)^loop_offset=.*$", "loop_offset=%s" % (repr(offset) if offset else "0"), want)
        if want != txt:
            if check:
                print("FAIL %s loop params differ from cue" % p); bad += 1
            else:
                open(p, "w").write(want); print("set", p)
    print("CUE %s files=%d loop=%d..%d lead_in=0 %s" % (cue["cue"], len(files), loop["start_sample"], loop["end_sample"], "FAIL" if bad else "OK"))
    return 1 if bad else 0

def sfx(path, d, check) -> int:
    """SFX/ambience (.sfx.json beside the audio): loop flag + start sample -> Godot import params.
    One-shot SFX (one_shot true, no loop block) must import with looping off."""
    if d.get("one_shot") and "loop" not in d:
        return sfx_one_shot(path, d, check)
    lp = d["loop"]
    sr = d["format"]["sample_rate"]
    if lp.get("lead_in_samples", 0) != 0 or lp["end_sample"] != lp["length_samples"]:
        print("FAIL %s: lead-in or loop end not at stream end" % d["asset"]); return 1
    p = os.path.join(os.path.dirname(path), d["file"] + ".import")
    txt = open(p).read()
    want = re.sub(r"(?m)^loop=.*$", "loop=%s" % ("true" if lp["loop"] else "false"), txt)
    off = lp["start_sample"] / sr
    want = re.sub(r"(?m)^loop_offset=.*$", "loop_offset=%s" % (repr(off) if off else "0"), want)
    bad = 0
    if want != txt:
        if check:
            print("FAIL %s loop params differ from sfx.json" % p); bad = 1
        else:
            open(p, "w").write(want); print("set", p)
    print("CUE %s sfx loop=%s %d..%d %s" % (d["asset"], lp["loop"], lp["start_sample"], lp["end_sample"], "FAIL" if bad else "OK"))
    return bad


def sfx_one_shot(path, d, check) -> int:
    folder = os.path.dirname(path)
    asset = d.get("asset") or os.path.splitext(os.path.basename(path))[0]
    fname = d.get("file")
    if not fname:
        for ext in (".wav", ".ogg"):
            if os.path.exists(os.path.join(folder, asset + ext)):
                fname = asset + ext
                break
    if not fname:
        print("FAIL %s: no audio file beside the sfx.json" % asset); return 1
    p = os.path.join(folder, fname + ".import")
    if not os.path.exists(p):
        print("FAIL %s: missing %s" % (asset, p)); return 1
    txt = open(p).read()
    if fname.endswith(".wav"):
        if "edit/loop_mode=0" not in txt:
            print("FAIL %s: wav one-shot must have edit/loop_mode=0" % p); return 1
        print("CUE %s sfx one_shot wav loop_mode=0 OK" % asset)
        return 0
    want = re.sub(r"(?m)^loop=.*$", "loop=false", txt)
    want = re.sub(r"(?m)^loop_offset=.*$", "loop_offset=0", want)
    bad = 0
    if want != txt:
        if check:
            print("FAIL %s one-shot must import loop=false" % p); bad = 1
        else:
            open(p, "w").write(want); print("set", p)
    print("CUE %s sfx one_shot loop=false %s" % (asset, "FAIL" if bad else "OK"))
    return bad

def one_shot(cue_path, cue, check) -> int:
    """Jingles (M40/M41): loop null + one_shot true -> every stem/alternate imports loop=false."""
    if not cue.get("one_shot"):
        print("FAIL %s: loop is null but one_shot is not true" % cue["cue"]); return 1
    files = [s["file"] for s in cue["stems"]] + [a["file"] for a in cue.get("alternates", [])]
    bad = 0
    for f in files:
        p = os.path.join(os.path.dirname(cue_path), f + ".import")
        txt = open(p).read()
        want = re.sub(r"(?m)^loop=.*$", "loop=false", txt)
        want = re.sub(r"(?m)^loop_offset=.*$", "loop_offset=0", want)
        if want != txt:
            if check:
                print("FAIL %s one-shot must import loop=false" % p); bad += 1
            else:
                open(p, "w").write(want); print("set", p)
    print("CUE %s files=%d one_shot length=%d lead_in=0 %s" % (cue["cue"], len(files), cue["length_samples"], "FAIL" if bad else "OK"))
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main())
