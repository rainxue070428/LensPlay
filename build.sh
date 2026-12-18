#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-build/LensPlay.app}"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/LensPlay.iconset"
for size in 16 32 128 256 512; do
    double_size=$((size * 2))
    sips -z "$size" "$size" Assets/LensPlay.png \
        --out "$temp/LensPlay.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z "$double_size" "$double_size" Assets/LensPlay.png \
        --out "$temp/LensPlay.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$temp/LensPlay.iconset"
swiftc -swift-version 5 -O -target arm64-apple-macosx26.0 Sources/*.swift -o "$temp/LensPlay"
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources"
cp Info.plist "$out/Contents/"
cp LICENSE "$out/Contents/Resources/LICENSE.txt"
cp "$temp/LensPlay.icns" "$out/Contents/Resources/"
cp "$temp/LensPlay" "$out/Contents/MacOS/"
if [[ "${LENSPLAY_PREVIEW:-0}" == 1 ]]; then
    version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
    plutil -replace CFBundleIdentifier -string "local.lensplay.macos.preview${version//./}" "$out/Contents/Info.plist"
    plutil -replace CFBundleName -string "LensPlay $version" "$out/Contents/Info.plist"
fi
codesign --force --sign - --identifier "$(plutil -extract CFBundleIdentifier raw "$out/Contents/Info.plist")" "$out"
codesign --verify --strict "$out"
