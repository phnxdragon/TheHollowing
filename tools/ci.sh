#!/usr/bin/env bash
# Local CI (until a repo host is chosen, D-23). Same steps as .github/workflows/ci.yml.
# Usage: tools/ci.sh [--m1-exit]   (--m1-exit fails on any placeholder)
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/home/box/tools/godot-4.7.2/godot}"
PIN="4.7.2.stable.official.ed1daf0bf"
LOG=tools/ci-logs; mkdir -p "$LOG"
fail=0
step() { # name, cmd...
  local name="$1"; shift
  printf '== %s\n' "$name"
  if "$@" >"$LOG/$name.log" 2>&1; then
    rg -N '^(TESTS|DATA|TEXT|ART|PLACEHOLDER|BOOT|EXPORT|LAYOUT|CUE|AUDIO_SYNC|CSV_IMPORT|CLEAN_IMPORT|ART_HASH|PLAYTEST)' "$LOG/$name.log" || true
    echo "   PASS"
  else
    rg -N 'ERROR|FAIL|error|Error' "$LOG/$name.log" | head -40
    tail -5 "$LOG/$name.log"; echo "   FAIL ($name, full log $LOG/$name.log)"; fail=1
  fi
}
G() { "$GODOT" --headless --path . "$@"; }

v="$("$GODOT" --headless --version 2>/dev/null | tail -1)"
echo "== engine $v"
[ "$v" = "$PIN" ] || { echo "   FAIL engine is not pinned $PIN"; exit 1; }
[ -d "${HOME}/.local/share/godot/export_templates/4.7.2.stable" ] || { echo "   FAIL export templates 4.7.2.stable missing"; exit 1; }

# UI/UX Lead layout checker (stdlib only, owned under docs/ui/; fails on nonzero exit).
step ui_layout_check python3 docs/ui/tools/check_layout.py -q
step ui_layout_selftest python3 docs/ui/tools/test_check_layout.py
# Import gate: CSVs must use importer="keep" (csv_translation crashed cold imports), then a cold
# --import in a scratch copy with no .godot/ (what a fresh clone / export machine does).
step csv_import tools/check_csv_import.sh
step clean_import tools/clean_import.sh
step import G --import
# Script/parse errors surface on import; treat them as failures.
if rg -q 'SCRIPT ERROR|Parse Error|Failed to load script' "$LOG/import.log"; then rg 'SCRIPT ERROR|Parse Error' -A2 "$LOG/import.log"; echo "   FAIL import has script errors"; fail=1; fi
step unit_tests G --script res://tests/run_tests.gd
step data_schema G --script res://tools/check_data.gd
step text_28x3 G --script res://tools/check_text.gd
if [ "${1:-}" = "--m1-exit" ]; then step placeholders G --script res://tools/placeholder_count.gd -- --require-zero
else step placeholders G --script res://tools/placeholder_count.gd; fi
step art_import G --script res://tools/check_art.gd
step art_hash_lock bash -c 'rg -v "^#" assets/art/import_manifest.md5 | md5sum -c --quiet'
# Music: loop import matches each cue.json; stems stay sample-aligned across 3 loops (M1-22/23).
step audio_cue_import bash -c 'rg -v "^#" assets/audio/import_manifest.md5 | md5sum -c --quiet || exit 1; for c in assets/audio/music/*/*.cue.json; do python3 tools/audio/apply_cue_import.py "$c" --check || exit 1; done'
step audio_sync tools/audio/sync_test.sh "$GODOT"
step boot_check G --quit-after 400 -- --boot-check
rg -q '^BOOT_CHECK' "$LOG/boot_check.log" || { echo "   FAIL boot check did not report"; fail=1; }
rm -rf exports/windows && mkdir -p exports/windows
step export_windows G --export-release "Windows Desktop" exports/windows/Hollowing.exe
if [ -f exports/windows/Hollowing.exe ]; then
  echo "EXPORT $(file -b exports/windows/Hollowing.exe) $(stat -c %s exports/windows/Hollowing.exe) bytes"
else echo "   FAIL no exe"; fail=1; fi
# Any script error anywhere fails the run (Godot can exit 0 on some of them).
if rg -l 'SCRIPT ERROR|Parse Error' "$LOG"/*.log >/dev/null 2>&1; then echo "== FAIL: script errors in $(rg -l 'SCRIPT ERROR|Parse Error' "$LOG"/*.log | tr '\n' ' ')"; fail=1; fi
echo "== iOS export: BLOCKED (M0-07, M0-07b) — skipped"
[ $fail -eq 0 ] && echo "== CI GREEN" || echo "== CI RED"
exit $fail
