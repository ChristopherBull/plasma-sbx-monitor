#!/bin/sh
# Build dist/sbx-monitor-VERSION.plasmoid from package/.
# Usage: tools/build-plasmoid.sh   (run from anywhere)
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$root/package/metadata.json")
out="$root/dist/sbx-monitor-$version.plasmoid"
mkdir -p "$root/dist"
rm -f "$out"
cd "$root/package"
zip -q -r -X "$out" . -x '.*'
echo "$out"
