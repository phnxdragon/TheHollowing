#!/usr/bin/env bash
# Rewrite assets/audio/import_manifest.md5 (hash lock) for cues with hash_locked=1 in
# data/audio/cues.csv, plus the cleared SFX. PLACEHOLDER cues (hash_locked=0) are left out.
set -euo pipefail
cd "$(dirname "$0")/../.."
{
  echo "# md5 hash lock of imported audio (written $(date '+%Y-%m-%d %H:%M %Z')); PLACEHOLDER cues excluded. Check: rg -v '^#' | md5sum -c"
  for c in $(awk -F, 'NR>1 && $3=="1" {print $1}' data/audio/cues.csv); do
    for f in assets/audio/music/$c/*.ogg assets/audio/music/$c/$c.cue.json; do echo "$(md5sum < "$f" | cut -c1-32)  $f"; done
  done
  for f in assets/audio/sfx/tuning_bell.wav assets/audio/sfx/amb_wind_gone.ogg assets/audio/sfx/sfx_error.wav assets/audio/sfx/sfx_buy.wav; do echo "$(md5sum < "$f" | cut -c1-32)  $f"; done
} > assets/audio/import_manifest.md5
