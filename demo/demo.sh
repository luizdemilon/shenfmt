#!/usr/bin/env bash
# Terminal demo: colorized before -> after -> detected style.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SF="$HERE/bin/shenfmt"
SAMPLE="$HERE/demo/sample.shen"

bar() { printf '\n\033[1;38;5;213m── %s\033[0m\n\n' "$1"; }

bar "input · demo/sample.shen (messy on purpose)"
"$SF" highlight "$SAMPLE"

bar "shenfmt · formatted (respect author line breaks, single space)"
"$SF" --color "$SAMPLE"

bar "shenfmt survey · detected style"
"$SF" survey "$SAMPLE"
