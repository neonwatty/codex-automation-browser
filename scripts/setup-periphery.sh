#!/bin/sh
# Keep the pinned macOS tool local to this checkout. Never download from a hook.
set -eu
cd "$(dirname "$0")/.."
version=3.8.0
digest=07d4e286e31dd79164df39097e0b59f533c94badbe18158464a455ea88a166d7
mkdir -p .tools
scratch=$(mktemp -d .tools/periphery.XXXXXXXX)
trap 'rm -rf "$scratch"' EXIT
curl --fail --silent --show-error --location --retry 2 --max-time 120 \
  "https://github.com/peripheryapp/periphery/releases/download/$version/periphery-$version.zip" \
  -o "$scratch/tool.zip"
echo "$digest  $scratch/tool.zip" | shasum -a 256 -c -
unzip -q "$scratch/tool.zip" periphery libIndexStore.dylib LICENSE.md -d "$scratch"
test "$("$scratch/periphery" version)" = "$version"
mkdir -p .tools/periphery
mv "$scratch/periphery" "$scratch/libIndexStore.dylib" "$scratch/LICENSE.md" .tools/periphery/
.tools/periphery/periphery version
