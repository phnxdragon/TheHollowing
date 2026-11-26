#!/usr/bin/env python3
"""Check a Godot movie-writer render of a cue against its stems (M1-22/M1-23).

The render plays every stem through ONE AudioStreamSynchronized for 3+ loops. The expected
signal is the sum of the decoded stems for that state, tiled by the loop length. One global
offset (Godot's start latency) is found once; if any stem drifted or a loop seam slipped by
even 1 sample, the residual in that loop would jump (checked per loop, plus a 1-sample
shifted control that must FAIL). Needs numpy + soundfile.
Usage: check_sync.py render.wav <cue> <stems.txt> <label> [loops]
  stems.txt: the stem files Godot reported as sounding (one per line).
"""
import json, sys
import numpy as np, soundfile as sf

def main() -> int:
    wav, cid, stems_txt, state = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
    loops = int(sys.argv[5]) if len(sys.argv) > 5 else 3
    D = "assets/audio/music/%s/" % cid
    cue = json.load(open(D + cid + ".cue.json"))
    L = cue["loop"]["length_samples"]
    files = [l.strip() for l in open(stems_txt) if l.strip()]
    exp = sum(sf.read(D + f, dtype="float64")[0] for f in files)
    got, sr = sf.read(wav, dtype="float64")
    assert sr == 48000, sr
    need = loops * L
    # Global start offset (Godot's start latency): least-squares fit of the first 1 s of the
    # expected mix over offsets 0..8000. (A raw dot product picked a louder window on M07's
    # sustained 60 BPM texture; the squared error does not.)
    N, S = 48000, 8000
    a = got[:N + S, 0]; b = exp[:N, 0]
    dots = np.correlate(a, b, "valid")
    c = np.concatenate([[0.0], np.cumsum(a ** 2)])
    energy = c[N:N + S + 1] - c[:S + 1]
    off = int(np.argmin(energy - 2 * dots))
    if len(got) < off + need:
        print("FAIL render too short: %d < %d" % (len(got), off + need)); return 1
    tiled = np.concatenate([exp] * loops)
    ok = True
    def rms_db(x): return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
    for k in range(loops):
        seg = got[off + k * L: off + (k + 1) * L]
        res = seg - tiled[k * L:(k + 1) * L]
        shifted = got[off + k * L + 1: off + (k + 1) * L + 1] - tiled[k * L:(k + 1) * L]
        r, rs = rms_db(res), rms_db(shifted)
        seam = np.abs(res[:256]).max() if k else 0.0
        good = r < -60 and rs > r + 20
        ok &= good
        print("loop %d: residual RMS %.1f dBFS, peak %.1f dBFS, seam peak %.1f dBFS, 1-sample-shift control %.1f dBFS %s"
              % (k + 1, r, 20 * np.log10(np.abs(res).max() + 1e-12), 20 * np.log10(seam + 1e-12), rs, "OK" if good else "FAIL"))
    print("AUDIO_SYNC %s %s stems=%d loops=%d offset=%d samples %s" % (cid, state, len(files), loops, off, "OK" if ok else "FAIL"))
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
