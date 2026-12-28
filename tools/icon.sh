#!/bin/bash
# Makes the program icons that $EXEICON uses from itch/art/icon.png:
#   itch/art/icon.icns   macOS
#   itch/art/icon.ico    Windows and Linux (without the margin macOS icons have)
# Run it after changing the icon, and commit the results. Needs macOS and ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/../itch/art"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir "$TMP/icon.iconset"
for s in 16 32 128 256 512; do
    sips -z $s $s icon.png --out "$TMP/icon.iconset/icon_${s}x${s}.png" > /dev/null
    sips -z $((s * 2)) $((s * 2)) icon.png --out "$TMP/icon.iconset/icon_${s}x${s}@2x.png" > /dev/null
done
iconutil -c icns "$TMP/icon.iconset" -o icon.icns

ffmpeg -v error -y -i icon.png -filter_complex \
    "crop=824:824,format=bgra,split=5[a][b][c][d][e];[a]scale=16:16:flags=area[a1];[b]scale=32:32:flags=area[b1];[c]scale=48:48:flags=area[c1];[d]scale=64:64:flags=area[d1];[e]scale=256:256:flags=area,format=rgba[e1]" \
    -map "[a1]" -map "[b1]" -map "[c1]" -map "[d1]" -map "[e1]" \
    -c:v bmp -c:v:4 png -frames:v 1 icon.ico
