#!/bin/sh
# Builds the Chrome Web Store upload: extension/dist/feed-limit-<version>.zip from the committed
# extension/src/ of HEAD. Same code as the dev install; background.js sees the store's update_url and
# turns live updates off. The store build drops the manifest "key" (the store assigns its own id).
set -eu
root=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$root" archive HEAD extension/src | tar -x -C "$tmp"
m="$tmp/extension/src/manifest.json"
python3 - "$m" <<'PY'
import json, sys
p = sys.argv[1]; m = json.load(open(p)); m.pop("key", None); json.dump(m, open(p, "w"), indent=2, ensure_ascii=False)
PY
version=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$m")
mkdir -p "$root/extension/dist"
out="$root/extension/dist/feed-limit-$version.zip"
rm -f "$out"
(cd "$tmp/extension/src" && zip -qrX "$out" . -x '.*')
echo "$out"
