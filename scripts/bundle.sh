#!/bin/bash
# Builds build/Island.app. Releases set ISLAND_VERSION and ISLAND_BUILD; otherwise Info.plist's own values stay.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
bin_path="$(swift build -c release --show-bin-path)"
output="$PWD/build"
mkdir -p "$output"
stage="$(mktemp -d "$output/.island.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Island.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin_path/Island" "$app/Contents/MacOS/Island"
install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
[ -z "${ISLAND_VERSION:-}" ] || plutil -replace CFBundleShortVersionString -string "$ISLAND_VERSION" "$app/Contents/Info.plist"
[ -z "${ISLAND_BUILD:-}" ] || plutil -replace CFBundleVersion -string "$ISLAND_BUILD" "$app/Contents/Info.plist"
install -m 644 Resources/nowplaying.js "$app/Contents/Resources/nowplaying.js"

# A real identity keeps the audio permission across rebuilds; ad hoc signing asks again each time.
identity="$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')"
codesign --force --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
rm -rf "$output/Island.app"
mv "$app" "$output/Island.app"
echo "Built $output/Island.app"
