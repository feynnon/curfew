#!/bin/sh
# Copies the committed extension/src/ of HEAD into extension/build/, the folder the dev Chrome loads
# (unpacked). The extension notices the change within ~6 s by itself (see extension/README "Live-Updates").
# Runs from the git hooks on main; by hand: sh extension/scripts/deploy.sh
set -eu
root=$(git rev-parse --show-toplevel)
out="${MOMBAN_EXT_BUILD:-$root/extension/build}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$root" archive HEAD extension/src | tar -x -C "$tmp"
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$tmp/extension/src/manifest.json"  # never ship a broken manifest
mkdir -p "$out"
# --delay-updates: changed files are renamed into place at the very end, so Chrome
# practically never sees half old, half new files.
rsync -a --delete --delay-updates "$tmp/extension/src/" "$out/"
echo "deployed $(git -C "$root" rev-parse --short HEAD) to $out"
