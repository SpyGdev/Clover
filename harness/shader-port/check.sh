#!/bin/bash
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/shader-check.XXXXXXXX")"
xcrun --sdk macosx clang -O1 -fobjc-arc -I"$HERE" -I"$HERE/../../tweak/Sources" \
    -framework AppKit -framework Metal -framework CoreGraphics -framework CoreText -framework ImageIO -framework Accelerate \
    "$HERE/check.m" "$HERE/../../tweak/Sources/Redesigned/Player/SGRSpectrum.m" -o "$OUT/check"
ln -s "$(cd "$1" && pwd)" "$OUT/ChromaShaders"
"$OUT/check" "$1"
