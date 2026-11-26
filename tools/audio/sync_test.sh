#!/usr/bin/env bash
# Every imported cue's stems stay sample-aligned through AudioStreamSynchronized across 3 loops
# (M1-22/M1-23). Renders through Godot's movie writer (deterministic, faster than real time;
# needs a display, so xvfb-run) and checks with tools/audio/check_sync.py (numpy + soundfile).
# Usage: tools/audio/sync_test.sh [godot]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${1:-${GODOT:-/home/box/tools/godot-4.7.2/godot}}"
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT
# cue state mods  (frames = 3 loops at 60 fps + 1 s margin)
CASES=(
  "M10 Fresh -"
  "M10 Fading -"
  "M16 Fresh -"
  "M16 Fading -"
  "M20 Fresh -"
  "M30 Default mist_tile"
  "M31 Default bell_boss"
  "M01 Default -"
  "M02 Default -"
  "M07 Default -"
)
for c in "${CASES[@]}"; do
  read -r cue st mods <<<"$c"; [ "$mods" = "-" ] && mods=""
  len=$(python3 -c "import json;print(json.load(open('assets/audio/music/$cue/$cue.cue.json'))['loop']['length_samples'])")
  frames=$(( (3 * len * 60 + 47999) / 48000 + 60 ))
  tag="${cue}_${st}_${mods:-none}"
  xvfb-run -a -s "-screen 0 640x480x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 64x64 \
    --write-movie "$OUT/$tag.avi" --fixed-fps 60 --quit-after "$frames" res://tests/audio/cue_sync_render.tscn \
    -- "cue=$cue" "state=$st" "mods=$mods" "stems_out=$OUT/$tag.txt" >"$OUT/$tag.log" 2>&1 \
    || { tail -20 "$OUT/$tag.log"; exit 1; }
  if rg -q 'SCRIPT ERROR' "$OUT/$tag.log"; then rg 'SCRIPT ERROR' -A2 "$OUT/$tag.log"; exit 1; fi
  ffmpeg -v error -y -i "$OUT/$tag.avi" -vn -acodec pcm_f32le "$OUT/$tag.wav"
  python3 tools/audio/check_sync.py "$OUT/$tag.wav" "$cue" "$OUT/$tag.txt" "$st+${mods:-none}" 3
done
