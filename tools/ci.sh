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
    rg -N '^(TESTS|DATA|TEXT|ART|PLACEHOLDER|BOOT|EXPORT|LAYOUT|CUE|AUDIO_SYNC|CSV_IMPORT|CLEAN_IMPORT|ART_HASH|PLAYTEST|PCK_PALETTE|SHRINE_LINEAGE_CHECK)' "$LOG/$name.log" || true
    echo "   PASS"
  else
    rg -N 'ERROR|FAIL|error|Error' "$LOG/$name.log" | head -40
    tail -5 "$LOG/$name.log"; echo "   FAIL ($name, full log $LOG/$name.log)"; fail=1
  fi
}
G() { "$GODOT" --headless --path . "$@"; }

# Isolated user:// per boot/playtest step so a shrine slot written by one
# process cannot redirect another process's SG-26 boot (or a leftover from
# a previous run on this machine).
with_clean_user() {
  local key="$1"; shift
  local dir="${TMPDIR:-/tmp}/hollowing-ci-user/${key}"
  rm -rf "$dir"
  mkdir -p "$dir"
  XDG_DATA_HOME="$dir" "$@"
}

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
step clean_import env RUNS=2 tools/clean_import.sh
# Fresh-clone safe: drop .godot/ and cold-import here first. That builds the class_name cache
# (.godot/global_script_class_cache.cfg) every --script tool below needs (DataTables, ...) and
# imports all assets. A crash (nonzero exit) or a missing cache stops the run.
rm -rf .godot
step import G --import
[ -f .godot/global_script_class_cache.cfg ] || { echo "   FAIL import did not build the class cache"; fail=1; }
[ $fail -eq 0 ] || { echo "== CI RED (import)"; exit 1; }
# Script/parse errors surface on import; treat them as failures.
if rg -q 'SCRIPT ERROR|Parse Error|Failed to load script' "$LOG/import.log"; then rg 'SCRIPT ERROR|Parse Error' -A2 "$LOG/import.log"; echo "   FAIL import has script errors"; fail=1; fi
step unit_tests G --script res://tests/run_tests.gd
step data_schema G --script res://tools/check_data.gd
step text_28x3 G --script res://tools/check_text.gd
if [ "${1:-}" = "--m1-exit" ]; then step placeholders G --script res://tools/placeholder_count.gd -- --require-zero
else step placeholders G --script res://tools/placeholder_count.gd; fi
step art_import G --script res://tools/check_art.gd
step art_hash_lock tools/check_art_hashes.sh
# Music: loop import matches each cue.json; stems stay sample-aligned across 3 loops (M1-22/23).
step audio_cue_import bash -c 'rg -v "^#" assets/audio/import_manifest.md5 | md5sum -c --quiet || exit 1; for c in assets/audio/music/*/*.cue.json assets/audio/sfx/*.sfx.json; do python3 tools/audio/apply_cue_import.py "$c" --check || exit 1; done'
step audio_sync tools/audio/sync_test.sh "$GODOT"
step boot_check with_clean_user boot_check G --quit-after 400 -- --boot-check
rg -q '^BOOT_CHECK' "$LOG/boot_check.log" || { echo "   FAIL boot check did not report"; fail=1; }
# First playable (M1-11/17): boot -> walk to the NPC -> talk -> Warden trigger -> battle -> field.
step playtest_win with_clean_user playtest_win G --fixed-fps 60 res://tests/play/first_playable.tscn -- expect=win
rg -q 'PLAYTEST .* PASS' "$LOG/playtest_win.log" || { echo "   FAIL playtest_win did not pass"; fail=1; }
step playtest_lose with_clean_user playtest_lose G --fixed-fps 60 res://tests/play/first_playable.tscn -- expect=lose
rg -q 'PLAYTEST .* PASS' "$LOG/playtest_lose.log" || { echo "   FAIL playtest_lose did not pass"; fail=1; }
# M1-32 caravan road: naming -> road -> fight 1 -> Tamar west gate.
step playtest_road with_clean_user playtest_road G --fixed-fps 60 res://tests/play/caravan_road.tscn --
rg -q 'PLAYTEST .* PASS' "$LOG/playtest_road.log" || { echo "   FAIL playtest_road did not pass"; fail=1; }
# QC-011: text box is visible on naming YES/NO, the opener, and one tutorial box.
# xvfb + opengl3: --headless cannot read a viewport texture.
step text_boxes_visible with_clean_user text_boxes_visible tools/check_text_boxes_visible.sh "$GODOT"
rg -q 'PLAYTEST TEXT_BOX_VISIBLE PASS' "$LOG/text_boxes_visible.log" || { echo "   FAIL text boxes were not visible"; fail=1; }
mkdir -p exports && touch exports/.gdignore   # keep Godot from importing export output
rm -rf exports/windows && mkdir -p exports/windows
step export_windows G --export-release "Windows Desktop" exports/windows/Hollowing.exe
if [ -f exports/windows/Hollowing.exe ]; then
  echo "EXPORT $(file -b exports/windows/Hollowing.exe) $(stat -c %s exports/windows/Hollowing.exe) bytes"
else echo "   FAIL no exe"; fail=1; fi
rm -rf exports/web && mkdir -p exports/web
step export_web G --export-release "Web" exports/web/index.html
if [ -f exports/web/index.pck ] && [ -f exports/web/index.wasm ]; then
  echo "EXPORT web $(du -sb exports/web | cut -f1) bytes (pck $(stat -c %s exports/web/index.pck), wasm $(stat -c %s exports/web/index.wasm))"
else echo "   FAIL no web export"; fail=1; fi
step web_pck_boot with_clean_user web_pck_boot "$GODOT" --headless --main-pack exports/web/index.pck --quit-after 400 -- --boot-check
rg -q '^BOOT_CHECK' "$LOG/web_pck_boot.log" || { echo "   FAIL web pck boot check did not report"; fail=1; }
# M1-15 QC gate: the shipped pck must not contain DEV_WARDEN.
if [ -f exports/web/index.pck ]; then
  if rg -a -q 'DEV_WARDEN' exports/web/index.pck; then
    echo "   FAIL exports/web/index.pck contains DEV_WARDEN"
    fail=1
  else
    echo "   pck has no DEV_WARDEN string"
  fi
fi
# QC-053 / M1-35: hash-locked hex palettes must be in the web pck and the Windows exe at the INDEX sha256.
step pck_palette python3 tools/check_pck_palette.py exports/web/index.pck exports/windows/Hollowing.exe
okn=$(rg -c 'PCK_PALETTE .* OK$' "$LOG/pck_palette.log" || true)
if [ "$okn" != 6 ]; then echo "   FAIL pck palette expected 6 OK, got ${okn:-0}"; fail=1; fi
# Render the dusk wall slot from the exported web pck (the Windows exe is not
# runnable on this Linux CI host). Looks for dusty rose (160,112,120).
step pck_palette_render with_clean_user pck_palette_render "$GODOT" --headless --main-pack exports/web/index.pck --quit-after 120 -- --dusk-palette-check
rg -q 'PCK_PALETTE_RENDER OK' "$LOG/pck_palette_render.log" || { echo "   FAIL dusk palette render from web pck"; fail=1; }
# M1-35: shrine save writes ch1_warden_won, a reboot from the slot keeps the flag, [9,10] stays inert.
step shrine_lineage with_clean_user shrine_lineage "$GODOT" --headless --main-pack exports/web/index.pck --quit-after 600 -- --shrine-lineage-check
rg -q 'SHRINE_LINEAGE_CHECK OK' "$LOG/shrine_lineage.log" || { echo "   FAIL shrine lineage check from web pck"; fail=1; }
# Any script error anywhere fails the run (Godot can exit 0 on some of them).
if rg -l 'SCRIPT ERROR|Parse Error' "$LOG"/*.log >/dev/null 2>&1; then echo "== FAIL: script errors in $(rg -l 'SCRIPT ERROR|Parse Error' "$LOG"/*.log | tr '\n' ' ')"; fail=1; fi
echo "== iOS export: BLOCKED (M0-07, M0-07b) — skipped"
[ $fail -eq 0 ] && echo "== CI GREEN" || echo "== CI RED"
exit $fail
