#!/usr/bin/env bash
# Art hash record lives in assets/art/INDEX.md ("```md5" block). Every imported art file must be listed
# and match, or be listed in the "```md5-placeholder" block (imported, not locked); a rev change
# updates the block in the same commit.
set -uo pipefail
cd "$(dirname "$0")/.."
blk="$(awk '/^```md5$/{f=1;next} /^```$/{f=0} f' assets/art/INDEX.md)"
[ -n "$blk" ] || { echo "ART_HASH no md5 block in assets/art/INDEX.md"; exit 1; }
echo "$blk" | md5sum -c --quiet || { echo "ART_HASH mismatch"; exit 1; }
ph="$(awk '/^```md5-placeholder$/{f=1;next} /^```$/{f=0} f' assets/art/INDEX.md)"
missing=0
while IFS= read -r f; do
  echo "$blk" | rg -qF "  $f" && continue
  echo "$ph" | rg -qxF "$f" && continue
  echo "ART_HASH not recorded: $f"; missing=1
done \
  < <(git ls-files -co --exclude-standard assets/art | rg -v '\.(import|md|md5)$')
echo "ART_HASH locked=$(echo "$blk" | wc -l) placeholder=$(echo "$ph" | rg -c . || echo 0) $([ $missing = 0 ] && echo OK || echo FAIL)"
exit $missing
