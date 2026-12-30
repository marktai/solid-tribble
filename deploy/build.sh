#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
engine=${GODOT:-godot}
mkdir -p dist/web dist/runtime
"$engine" --headless --path godot --import
"$engine" --headless --path godot --export-release Web ../dist/web/index.html
"$engine" --headless --path godot --export-release Linux ../dist/runtime/godot
for file in dist/web/index.wasm dist/web/index.js dist/web/index.pck; do
    gzip -9 -c "$file" > "$file.gz"
done
test -s dist/runtime/godot.pck
