#!/bin/bash
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
rust="$1"
xcrun clang -fobjc-arc -framework Foundation -lz "$here/draft.m" "$here/companion/Draft.m" \
    "$rust/target/aarch64-apple-darwin/debug/libclover_wgsl.a" -o "$rust/draft"
"$rust/draft" "$2" "$3"
