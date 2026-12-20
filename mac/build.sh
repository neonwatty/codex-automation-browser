#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
sh mac/web.sh
swift build --package-path mac --disable-automatic-resolution --enable-index-store -j 6
output=mac/.build/debug
contents=mac/.build/Bonsai.app/Contents
mkdir -p "$contents/MacOS" "$contents/Resources"
cp mac/Info.plist "$contents/"
cp "$output/Companion" "$contents/MacOS/"
cp dist/app.js dist/styles.css dist/index.html "$contents/Resources/"
for bundle in "$output"/*.bundle; do
  ditto "$bundle" "$contents/Resources/$(basename "$bundle")"
done
codesign --force --sign - mac/.build/Bonsai.app
codesign --verify --strict mac/.build/Bonsai.app
