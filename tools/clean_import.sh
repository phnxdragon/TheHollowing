#!/usr/bin/env bash
# Import gate: copy the tracked + untracked-not-ignored files (no .godot/, no exports/) to a
# scratch dir and run a cold `godot --headless --import` there, RUNS times (default 3).
# Fails on a crash/nonzero exit or on script errors. Exports depend on a clean import.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/home/box/tools/godot-4.7.2/godot}"
RUNS="${RUNS:-3}"
fail=0
for i in $(seq 1 "$RUNS"); do
  d="$(mktemp -d /tmp/clean_import.XXXXXX)"
  git ls-files -co --exclude-standard -z | tar --null -T - -cf - | tar -xf - -C "$d"
  log="$d.log"
  timeout 900 "$GODOT" --headless --path "$d" --import >"$log" 2>&1; rc=$?
  if [ $rc -ne 0 ]; then echo "CLEAN_IMPORT run=$i exit=$rc FAIL"; tail -5 "$log"; fail=1
  elif rg -q 'SCRIPT ERROR|Parse Error|Failed to load script|malloc\(\)|Segmentation' "$log"; then echo "CLEAN_IMPORT run=$i errors FAIL"; rg 'SCRIPT ERROR|Parse Error|malloc|Segmentation' "$log" | head -5; fail=1
  else echo "CLEAN_IMPORT run=$i OK"; rm -rf "$d" "$log"; fi
done
exit $fail
