#!/usr/bin/env bash
# Every data CSV must be imported with importer="keep" (read raw by DataTables). Godot's default
# csv_translation importer on a clean checkout (no .import, no .godot/) intermittently aborted
# `godot --import` with heap corruption ("malloc(): unaligned tcache chunk detected") on 4.7.2.
set -uo pipefail
cd "$(dirname "$0")/.."
bad=0; n=0
while IFS= read -r f; do
  n=$((n+1))
  if [ ! -f "$f.import" ]; then echo "CSV_IMPORT missing $f.import"; bad=1
  elif ! rg -q '^importer="keep"$' "$f.import"; then echo "CSV_IMPORT not keep: $f.import"; bad=1
  elif ! git ls-files --error-unmatch "$f.import" >/dev/null 2>&1 && git ls-files --error-unmatch "$f" >/dev/null 2>&1; then
    echo "CSV_IMPORT untracked: $f.import (commit it with the CSV)"; bad=1; fi
done < <(git ls-files -co --exclude-standard '*.csv')
echo "CSV_IMPORT csv=$n $([ $bad = 0 ] && echo OK || echo FAIL)"
exit $bad
