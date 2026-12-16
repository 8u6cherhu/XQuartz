#!/bin/bash
# Build from the local working tree, including uncommitted xserver changes.
set -euo pipefail
cd "$(dirname "$0")/.."
profile=arm64
options=(-Doptimization=3 -Ddebug=false -Db_lto=true -Db_lto_mode=thin)
cpu="-mcpu=apple-m1"

server=src/xquartz/xserver
proto=src/xorg/proto/xorgproto
if [[ ! -f $proto/meson.build || ! -f $server/meson.build ]]; then
    echo "Initialize missing submodules with git submodule update --init --depth 1 src/xquartz/xserver src/xorg/proto/xorgproto" >&2
    exit 1
fi
for tool in clang ninja meson pkg-config xcrun; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
if [[ ! -f /opt/X11/include/GL/gl.h ]]; then
    echo "XQuartz development files required in /opt/X11" >&2
    exit 1
fi

root="$PWD/.local"
cross=()
if [[ $(uname -m) == x86_64 || ${CROSS_ARM64:-0} == 1 ]]; then
    profile=arm64-cross
    cross=(--cross-file "$PWD/lab/arm64.ini")
fi
build="$root/$profile"
sdk="$root/protocol-sdk"
export MACOSX_DEPLOYMENT_TARGET=26.0
export CC=clang OBJC=clang
export PKG_CONFIG_LIBDIR=/opt/X11/lib/pkgconfig:/opt/X11/share/pkgconfig
export PKG_CONFIG_PATH="$sdk/share/pkgconfig"
export CPATH=/opt/X11/include
if [[ ! -f "$root/protocol/build.ninja" ]]; then
    meson setup "$root/protocol" "$proto" --prefix="$sdk" -Dlegacy=true
fi
meson install -C "$root/protocol" --only-changed --quiet
pkg-config --atleast-version=1.5.0 applewmproto
export CFLAGS="$cpu -fstack-protector-strong"
CFLAGS="$CFLAGS -D_FORTIFY_SOURCE=2"
export OBJCFLAGS="$CFLAGS"
export CFLAGS_FOR_BUILD="-O2" OBJCFLAGS_FOR_BUILD="-O2"
mkdir -p "$build"
if [[ ! -f "$build/build.ninja" ]]; then
    meson setup "$build" "$server" ${cross[@]+"${cross[@]}"} --prefix=/opt/X11 --wrap-mode=nofallback \
        "${options[@]}" -Dxquartz=true -Dxvfb=true -Dxorg=false -Dxnest=false \
        -Dxephyr=false -Dxcsecurity=true -Dapple-application-name=XQuartzLab \
        -Dbundle-id-prefix=org.xquartzlab.preview \
        -Ddocs=false -Ddevel-docs=false -Ddocs-pdf=false
fi
bin=hw/xquartz/mach-startup
ninja -C "$build" -j "${JOBS:-4}" "$bin/X11.bin" "$bin/X11" "$bin/Xquartz" \
    hw/xquartz/bundle/Info.plist hw/vfb/Xvfb
echo "Built $build/$bin/X11.bin and $build/hw/vfb/Xvfb"

# Stage only the development app. It uses its own Mach service and preferences.
bundle="$build/XQuartzLab.app/Contents"
assets="$server/hw/xquartz/bundle"
mkdir -p "$bundle/MacOS"
ditto "$assets/Resources" "$bundle/Resources"
cp "$build/hw/xquartz/bundle/Info.plist" "$assets/PkgInfo" "$bundle/"
cp "$build/$bin/X11" "$build/$bin/X11.bin" "$assets/X11.sh" "$bundle/MacOS/"
chmod +x "$bundle/MacOS/X11.sh"
plutil -lint "$bundle/Info.plist"
codesign --force --sign - "$bundle/MacOS/X11.sh"
codesign --force --sign - "$bundle/MacOS/X11.bin"
codesign --force --sign - "$build/XQuartzLab.app"
codesign --verify --strict --deep "$build/XQuartzLab.app"
