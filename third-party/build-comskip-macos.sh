#!/bin/sh
# Builds Comskip for the Mac app: one program for Apple silicon and Intel, linked against the
# FFmpeg libraries made by tools/build-ffmpeg-macos.sh. Comskip is under the GPL; the app carries
# it as a separate program next to the server, with its licence.
#   tools/build-comskip-macos.sh <Comskip source folder> <folder with argtable3.c and argtable3.h> [FFmpeg output folder] [output folder]
set -eu
SRC=${1:?the folder of the Comskip source}
ARGTABLE=${2:?the folder with argtable3.c and argtable3.h}
FF=${3:-build/ffmpeg-macos}
OUT=${4:-build/comskip-macos}
MIN=13.0
SDK=$(xcrun --sdk macosx --show-sdk-path)
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd); FF=$(cd "$FF" && pwd); SRC=$(cd "$SRC" && pwd); ARGTABLE=$(cd "$ARGTABLE" && pwd)

SOURCES="comskip.c mpeg2dec.c platform.c video_out_dx.c ccextratorwin/608.c ccextratorwin/ccextractor.c \
  ccextratorwin/encoding.c ccextratorwin/general_loop.c ccextratorwin/myth.c"
# What Comskip's own configure script would define: its name and version, read from comskip.h.
VERSION=$(sed -nE 's/.*PACKAGE_STRING[^0-9.]*([0-9.]*).*/\1/p' "$SRC/comskip.h" | head -1)
for arch in arm64 x86_64; do
  LIBS=$(PKG_CONFIG_LIBDIR="$FF/$arch/lib/pkgconfig" pkg-config --static --libs libavformat libavcodec libswscale libavutil)
  INCS=$(PKG_CONFIG_LIBDIR="$FF/$arch/lib/pkgconfig" pkg-config --cflags libavformat libavcodec libswscale libavutil)
  (cd "$SRC" && clang -arch "$arch" -mmacosx-version-min=$MIN -isysroot "$SDK" -O2 -w \
      -DPROCESS_CC -DDONATOR -DHAVE_argtable3 "-DPACKAGE_STRING=\"Comskip ${VERSION:-0}\"" -I"$ARGTABLE" $INCS \
      $SOURCES "$ARGTABLE/argtable3.c" $LIBS -lm -lpthread -o "$OUT/comskip-$arch") \
    || { echo "the $arch build of Comskip failed" >&2; exit 1; }
done
lipo -create -output "$OUT/comskip" "$OUT/comskip-arm64" "$OUT/comskip-x86_64"
strip -x "$OUT/comskip"
rm -f "$OUT/comskip-arm64" "$OUT/comskip-x86_64"
cp "$SRC/LICENSE" "$OUT/Comskip-LICENSE.txt"
# argtable3 is built into the program; its licence asks to be passed on with it.
for l in "$ARGTABLE/LICENSE" "$ARGTABLE/../LICENSE"; do
  [ -f "$l" ] && cp "$l" "$OUT/argtable3-LICENSE.txt" && break
done
{
  echo "Comskip, built from https://github.com/erikkaashoek/Comskip at commit $(git -C "$SRC" rev-parse HEAD 2>/dev/null || echo unknown),"
  echo "with argtable3 (https://github.com/argtable/argtable3) and the FFmpeg libraries described in FFmpeg-BUILD.txt."
  echo "Licence: GNU General Public License 2, see Comskip-LICENSE.txt. The scripts that built it are at"
  echo "https://github.com/iherdt/tvfable-server/tree/main/third-party"
} > "$OUT/BUILD.txt"
lipo -archs "$OUT/comskip"; ls -l "$OUT/comskip" | awk '{print $5 " bytes"}'
