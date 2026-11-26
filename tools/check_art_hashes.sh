#!/usr/bin/env bash
# Art hash record lives in assets/art/INDEX.md ("```md5" block). Every imported art file must be listed
# and match; a rev change updates the block in the same commit.
set -uo pipefail
cd "$(dirname "$0")/.."
blk="$(awk '/^```md5$/{f=1;next} /^```$/{f=0} f' assets/art/INDEX.md)"
[ -n "$blk" ] || { echo "ART_HASH no md5 block in assets/art/INDEX.md"; exit 1; }
echo "$blk" | md5sum -c --quiet || { echo "ART_HASH mismatch"; exit 1; }
missing=0
while IFS= read -r f; do echo "$blk" | rg -qF "  $f" || { echo "ART_HASH not recorded: $f"; missing=1; }; done \
  < <(git ls-files -co --exclude-standard assets/art | rg -v '\.(import|md|md5)$')
echo "ART_HASH files=$(echo "$blk" | wc -l) $([ $missing = 0 ] && echo OK || echo FAIL)"
exit $missing
