#!/usr/bin/env bash
# Idempotence gate (M2): format twice and assert the second pass changes nothing
# (format(format(x)) == format(x)). This is the formatter's core correctness
# property and is independent of code style, so any real Shen source is a valid
# input. With no args, checks shenfmt's own sources.
#
#   ./test/idempotence.sh                       # self
#   ./test/idempotence.sh /path/to/shen-sources # a corpus
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SHENFMT="$HERE/bin/shenfmt"

roots=("$@")
[ ${#roots[@]} -eq 0 ] && roots=("$HERE/src" "$HERE/host")

a=$(mktemp)
b=$(mktemp)
trap 'rm -f "$a" "$b"' EXIT

fail=0
n=0
while IFS= read -r -d '' f; do
  n=$((n + 1))
  "$SHENFMT" "$f" >"$a" 2>/dev/null
  "$SHENFMT" "$a" >"$b" 2>/dev/null
  if ! diff -q "$a" "$b" >/dev/null 2>&1; then
    echo "NON-IDEMPOTENT: $f"
    fail=$((fail + 1))
  fi
done < <(find "${roots[@]}" -name '*.shen' -print0)

echo "idempotent: $((n - fail))/$n"
[ "$fail" -eq 0 ]
