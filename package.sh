#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
command -v dmgbuild >/dev/null || { echo 'Install dmgbuild as described in CONTRIBUTING.md.' >&2; exit 1; }
version="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
name="LensPlay-$version-arm64"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
app="$temp/LensPlay.app"
mkdir -p dist
swiftc Sources/Geometry.swift Tests/GeometryTests.swift -o "$temp/tests"
"$temp/tests"
./build.sh "$app"
codesign --verify --deep --strict "$app"
test "$(lipo -archs "$app/Contents/MacOS/LensPlay")" = arm64
swift Tools/Installer.swift "$temp"
dmgbuild -s Tools/dmg.py -D "app=$app" -D "background=$temp/install.png" "LensPlay $version" "$temp/$name.dmg"
hdiutil verify "$temp/$name.dmg"
ditto -c -k --keepParent --norsrc --noextattr --noacl "$app" "$temp/$name.zip"
mkdir -p "$temp/unpacked"
ditto -x -k "$temp/$name.zip" "$temp/unpacked"
codesign --verify --deep --strict "$temp/unpacked/LensPlay.app"
mv "$temp/$name.dmg" "$temp/$name.zip" dist/
cd dist
shasum -a 256 "$name.dmg" "$name.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
