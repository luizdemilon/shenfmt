#!/usr/bin/env bash
# Byte-exact round-trip check (M1 losslessness gate): for every .shen under the
# given paths, assert that `shenfmt FILE` reproduces FILE exactly. This is a
# property of the parser+renderer and is independent of code style, so any real
# Shen source is a valid input. With no args, checks shenfmt's own sources.
#
#   ./test/roundtrip.sh                       # self
#   ./test/roundtrip.sh /path/to/shen-sources # a corpus
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHENFMT="$HERE/bin/shenfmt"

roots=("$@")
[ ${#roots[@]} -eq 0 ] && roots=("$HERE/src" "$HERE/host")

fail=0
n=0
while IFS= read -r -d '' f; do
  n=$((n + 1))
  if ! "$SHENFMT" __identity "$f" | diff -q - "$f" >/dev/null 2>&1; then
    echo "FAIL: $f"
    fail=$((fail + 1))
  fi
done < <(find "${roots[@]}" -name '*.shen' -print0)

echo "round-trip: $((n - fail))/$n byte-exact"
[ "$fail" -eq 0 ]
