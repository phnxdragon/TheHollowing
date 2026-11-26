#!/usr/bin/env bash
# QC-011 / QC-022 merge gate: capture naming YES/NO, the road opener, and a real
# fight-1 tutorial prompt (02/03). The tutorial leg must fail when the text layer
# is hidden (it samples the box interior, not the command-box border).
# Needs a real renderer (xvfb + opengl3). --headless uses the dummy driver and cannot
# read a viewport texture.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${1:-${GODOT:-/home/box/tools/godot-4.7.2/godot}}"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT
xvfb-run -a -s "-screen 0 640x480x24" "$GODOT" --path . --rendering-driver opengl3 \
  --fixed-fps 60 res://tests/play/text_boxes_visible.tscn >"$out" 2>&1 \
  || { tail -40 "$out"; exit 1; }
if rg -q 'SCRIPT ERROR|Parse Error' "$out"; then
  rg 'SCRIPT ERROR|Parse Error' -A2 "$out"
  exit 1
fi
cat "$out"
rg -q 'PLAYTEST TEXT_BOX_VISIBLE PASS' "$out"
echo "TEXT_BOX_VISIBLE OK"
