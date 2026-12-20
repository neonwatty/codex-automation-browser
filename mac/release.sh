#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift build --package-path mac --build-system native --disable-automatic-resolution \
  --scratch-path mac/.build/release-check --enable-index-store -j 6 -c release --product Shadow
