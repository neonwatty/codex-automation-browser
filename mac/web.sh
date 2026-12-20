#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
node_modules/.bin/esbuild app=client/main.js styles=styles.css --outdir=dist --bundle --minify --platform=browser
cp index.html dist/
