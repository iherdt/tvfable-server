#!/bin/sh
# Builds the FFmpeg that goes inside the Mac app: one program for Apple silicon and Intel, from the
# FFmpeg source, under the LGPL (no GPL or nonfree parts). It copies streams and decodes the common
# formats; it has no encoders, filters or devices, because the server never encodes.
#   tools/build-ffmpeg-macos.sh <ffmpeg source archive> [output folder]
# Output: <out>/ffmpeg (universal), <out>/<arch>/ (headers and static libraries, used to build
# Comskip), <out>/FFmpeg-LICENSE.txt and <out>/BUILD.txt (how it was built).
set -eu
ARCHIVE=${1:?the FFmpeg source archive, for example ffmpeg-9.0.2.tar.xz}
OUT=${2:-build/ffmpeg-macos}
MIN=13.0
JOBS=${JOBS:-6}
SDK=$(xcrun --sdk macosx --show-sdk-path)
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

CONFIG="--disable-shared --enable-static --enable-pic --disable-doc --disable-debug \
  --disable-ffplay --disable-ffprobe --disable-autodetect --enable-securetransport --enable-zlib \
  --disable-encoders --disable-filters --disable-devices"

for arch in arm64 x86_64; do
  WORK="$OUT/work-$arch"
  rm -rf "$WORK" "$OUT/$arch" && mkdir -p "$WORK"
  tar -xf "$ARCHIVE" -C "$WORK" --strip-components 1
  FLAGS="-arch $arch -mmacosx-version-min=$MIN -isysroot $SDK"
  EXTRA=""
  [ "$arch" = x86_64 ] && EXTRA="--enable-cross-compile"
  # Without an assembler for x86 the Intel build still works, only slower when decoding.
  [ "$arch" = x86_64 ] && ! command -v nasm >/dev/null 2>&1 && EXTRA="$EXTRA --disable-x86asm"
  (cd "$WORK" && ./configure --prefix="$OUT/$arch" --arch="$arch" --target-os=darwin $EXTRA \
      --cc="clang" --extra-cflags="$FLAGS" --extra-ldflags="$FLAGS" $CONFIG \
    && nice -n 10 make -j"$JOBS" && make install) > "$OUT/build-$arch.log" 2>&1 \
    || { echo "the $arch build failed, see $OUT/build-$arch.log" >&2; exit 1; }
  cp "$WORK/COPYING.LGPLv2.1" "$OUT/FFmpeg-LICENSE.txt"
  rm -rf "$WORK"
done

lipo -create -output "$OUT/ffmpeg" "$OUT/arm64/bin/ffmpeg" "$OUT/x86_64/bin/ffmpeg"
strip -x "$OUT/ffmpeg"
{
  echo "FFmpeg, built from $(basename "$ARCHIVE") (https://ffmpeg.org/releases/) for macOS $MIN and later."
  echo "sha256 of the source archive: $(shasum -a 256 "$ARCHIVE" | cut -d' ' -f1)"
  echo "configure options: $CONFIG" | tr -s ' '
  echo "Licence: GNU Lesser General Public License 2.1 or later, see FFmpeg-LICENSE.txt. The script that built it is at"
  echo "https://github.com/iherdt/tvfable-server/tree/main/third-party"
} > "$OUT/BUILD.txt"
"$OUT/ffmpeg" -hide_banner -version | head -3
lipo -archs "$OUT/ffmpeg"
ls -l "$OUT/ffmpeg" | awk '{print $5 " bytes"}'
