#!/bin/sh
set -eu
umask 077
case "${1:-}" in
  /*) output=$1 ;;
  *) echo "Supply a new absolute output directory." >&2; exit 1 ;;
esac
cd "$(dirname "$0")/.."
sh mac/web.sh
sh mac/release.sh
mkdir "$output"
mkdir "$output/dist"
cp dist/index.html dist/app.js dist/styles.css "$output/dist/"
cp mac/.build/release-check/release/Shadow "$output/"
codesign --verify --strict "$output/Shadow"
cp mac/run-origin.sh "$output/start"
chmod 700 "$output/start"
