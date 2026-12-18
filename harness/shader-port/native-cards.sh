#!/bin/bash
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
SOURCE="$HERE/../../tweak/Sources/Shared/ShaderPort"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/native-cards.XXXXXXXX")"
trap 'rm -f "$OUT/test"; rmdir "$OUT"' EXIT

xcrun --sdk macosx clang -O2 -fobjc-arc -Wall -Werror -I"$SOURCE" \
    -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO \
    "$HERE/native-cards.m" "$SOURCE/SGPortCardDrawing.m" -o "$OUT/test"
"$OUT/test" "$@"
