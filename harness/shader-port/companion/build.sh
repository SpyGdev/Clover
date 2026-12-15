#!/usr/bin/env bash
set -euo pipefail

if [[ $# != 1 || -e "$1" ]]; then
    echo "Usage: bash $0 <new-output.dylib>" >&2
    exit 2
fi

here="$(cd "$(dirname "$0")" && pwd -P)"
sources="$(cd "$here/../../../tweak/Sources" && pwd)"
engine="$sources/Shared/ShaderPort"
rust="${CLOVER_RUST_OUT:-$(cd "$(dirname "$1")" && pwd)/rust}"
archive="$rust/target/aarch64-apple-ios/release/libclover_wgsl.a"
if [[ ! -f "$archive" ]]; then bash "$here/../wgsl/build.sh" "$rust"; fi
work="$(mktemp -d "${TMPDIR:-/tmp}/shaders-companion.XXXXXXXX")"
trap 'rm -f "$work/"*.o "$work/Shaders.dylib"; rmdir "$work"' EXIT

compiler=(xcrun --sdk iphoneos clang -target arm64-apple-ios16.1)
flags=(-Os -fobjc-arc -Wall -Werror -fvisibility=hidden -DSG_SHADER_COMPANION=1 -I"$sources")
objects=()
for source in "$here/"*.m "$engine/"*.m; do
    object="$work/$(basename "$source" .m).o"
    prefix=()
    if [[ "$source" == "$engine/"* ]]; then prefix=(-I"$here" -include Host.h); fi
    "${compiler[@]}" "${flags[@]}" ${prefix[@]+"${prefix[@]}"} -c "$source" -o "$object"
    objects+=("$object")
done

"${compiler[@]}" -dynamiclib "${objects[@]}" \
    "$archive" -lz -framework UniformTypeIdentifiers -Wl,-dead_strip -Wl,-exported_symbols_list,/dev/null \
    -lobjc -framework Foundation -framework CoreFoundation -framework CoreGraphics \
    -framework UIKit -framework QuartzCore -framework Metal -framework AVFoundation \
    -framework CoreMedia -framework CoreVideo -framework CoreMotion -framework Accelerate \
    -framework CoreText -framework ImageIO -framework WebKit -framework MediaPlayer \
    -Wl,-install_name,@rpath/Shaders.dylib -Wl,-no_adhoc_codesign -o "$work/Shaders.dylib"
cp -n "$work/Shaders.dylib" "$1"
