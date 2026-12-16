#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
build=.local/arm64
if [[ $(uname -m) == x86_64 || ${CROSS_ARM64:-0} == 1 ]]; then
    build=.local/arm64-cross
fi
stage="$build/XQuartzLab"
mkdir -p "$stage" dist
ditto "$build/XQuartzLab.app" "$stage/XQuartzLab.app"
cp "$build/hw/xquartz/mach-startup/Xquartz" "$stage/"
cp lab/{launch,README.md,rootless.patch} src/xquartz/xserver/COPYING "$stage/"
chmod +x "$stage/launch"
codesign --force --sign - "$stage/Xquartz"
codesign --verify --strict --deep "$stage/XQuartzLab.app"
binary="$stage/XQuartzLab.app/Contents/MacOS/X11.bin"
for executable in "$binary" "$stage/XQuartzLab.app/Contents/MacOS/X11" "$stage/Xquartz"; do
    lipo -verify_arch arm64 "$executable"
done
{
    git rev-parse HEAD
    git submodule status src/xorg/proto/xorgproto src/xquartz/xserver
    xcodebuild -version
    meson --version
    otool -L "$binary"
} > "$stage/BUILD.txt"
if grep -Eq '/opt/homebrew/|/Users/runner/' "$stage/BUILD.txt"; then
    echo 'Unexpected non-portable library dependency' >&2
    exit 1
fi
archive=XQuartzLab-arm64-$(git rev-parse --short=12 HEAD).zip
ditto -c -k --keepParent "$stage" "dist/$archive"
cd dist
shasum -a 256 "$archive" > "$archive.sha256"
