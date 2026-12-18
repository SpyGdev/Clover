#!/bin/bash
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(mktemp -d "${TMPDIR:-/tmp}/shader-check.XXXXXXXX")"
spectrum="$HERE/../../tweak/Sources/Redesigned/Player/SGRSpectrum.m"
extra=()
if [[ -f "$spectrum" ]]; then
    extra=(-DCLOVER_CHECK_HOST_SPECTRUM=1 "$spectrum")
else
    echo "Host spectrum implementation unavailable; skipping host audio test." >&2
fi
xcrun --sdk macosx clang -O1 -fobjc-arc -I"$HERE" -I"$HERE/../../tweak/Sources" \
    -framework AppKit -framework Metal -framework CoreGraphics -framework CoreText -framework ImageIO -framework Accelerate \
    "$HERE/check.m" ${extra[@]+"${extra[@]}"} -o "$OUT/check"
ln -s "$(cd "$1" && pwd)" "$OUT/ChromaShaders"
"$OUT/check" "$1"
