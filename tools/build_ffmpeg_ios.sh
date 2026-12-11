#!/usr/bin/env bash
set -euo pipefail

VERSION="7.0.1"
DEST="${1:-$PWD/.build/ffmpeg-ios}"
WORK="${TMPDIR:-/tmp}/fnv-ffmpeg-ios-${VERSION}"
ARCHIVE="$WORK/ffmpeg-${VERSION}.tar.xz"
SOURCE="$WORK/ffmpeg-${VERSION}"

mkdir -p "$WORK" "$DEST"
if [[ ! -d "$SOURCE" ]]; then
    curl -fL --retry 3 "https://ffmpeg.org/releases/ffmpeg-${VERSION}.tar.xz" -o "$ARCHIVE"
    tar -xf "$ARCHIVE" -C "$WORK"
fi

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CC="$(xcrun --sdk iphoneos --find clang)"
AR="$(xcrun --sdk iphoneos --find ar)"
RANLIB="$(xcrun --sdk iphoneos --find ranlib)"

cd "$SOURCE"
./configure \
    --prefix="$DEST" \
    --incdir="$DEST/include" \
    --libdir="$DEST/lib" \
    --target-os=darwin \
    --arch=arm64 \
    --cc="$CC" \
    --ar="$AR" \
    --ranlib="$RANLIB" \
    --sysroot="$SDK" \
    --enable-cross-compile \
    --enable-static \
    --disable-shared \
    --disable-programs \
    --disable-doc \
    --disable-debug \
    --disable-network \
    --disable-autodetect \
    --disable-everything \
    --disable-x86asm \
    --enable-avcodec \
    --enable-avutil \
    --enable-decoder=bink,binkaudio_dct,binkaudio_rdft \
    --enable-pic \
    --extra-cflags="-arch arm64 -miphoneos-version-min=16.0" \
    --extra-ldflags="-arch arm64 -miphoneos-version-min=16.0"

make -j"$(sysctl -n hw.ncpu)"
make install
echo "FFmpeg ${VERSION} iOS arm64 installed at ${DEST}"
