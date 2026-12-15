#!/bin/bash
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/cards-check.XXXXXXXX")"
xcrun --sdk macosx clang -fobjc-arc -I"$HERE" -I"$HERE/../../tweak/Sources" \
    -framework AppKit -framework WebKit -framework CoreGraphics "$HERE/cards.m" -o "$OUT/cards"
"$OUT/cards" "$1"
