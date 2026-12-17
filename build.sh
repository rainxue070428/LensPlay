#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-build/LensPlay.app}"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/LensPlay.iconset"
swift Tools/Icon.swift "$temp/LensPlay.iconset"
iconutil -c icns "$temp/LensPlay.iconset"
swiftc -swift-version 5 -O -target arm64-apple-macosx26.0 Sources/*.swift -o "$temp/LensPlay"
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources"
cp Info.plist "$out/Contents/"
cp LICENSE "$out/Contents/Resources/LICENSE.txt"
cp "$temp/LensPlay.icns" "$out/Contents/Resources/"
cp "$temp/LensPlay" "$out/Contents/MacOS/"
codesign --force --sign - --identifier local.lensplay.macos "$out"
codesign --verify --strict "$out"
