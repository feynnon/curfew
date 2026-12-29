#!/bin/bash
# Installs Momban for the current user: ~/Applications/Momban.app, ~/.local/bin/momban, a LaunchAgent that keeps the app running.
# An installation under the old name curfew moves along (scripts/migrate.sh).
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD="${MOMBAN_BUILD:-build}"  # tests: a stand-in for the app
[ -d "$BUILD/Momban.app" ] && [ -x "$BUILD/momban" ] || scripts/build.sh
. scripts/migrate.sh
migrate_check "$BUILD/momban"

launchctl bootout "gui/$(id -u)/org.momban.agent" 2>/dev/null || true
mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
rm -rf "${HOME:?}/Applications/Momban.app"; cp -R "$BUILD/Momban.app" "$NEW_APP"
install -m 755 "$BUILD/momban" "$NEW_CLI"

# Chrome extension (extension/): native messaging host = the momban CLI. Allowed: the unpacked dev
# install (id = hash of its folder; the old feed-limit path still points here via a symlink), the Web Store
# id once there is one (MOMBAN_STORE_EXT_ID), and whatever was allowed before, also under the old name.
LEGACY="$HOME/PycharmProjects/linkedin-feed-limit/extension"
for browser in "Google/Chrome" "Google/Chrome Beta" "Chromium"; do
  [ -d "$DATA/$browser" ] || continue
  mkdir -p "$DATA/$browser/NativeMessagingHosts"
  python3 - "$DATA/$browser/NativeMessagingHosts" "$NEW_CLI" "${MOMBAN_STORE_EXT_ID:-}" "$PWD/extension/build" "$([ ! -e "$LEGACY" ] || echo "$LEGACY")" <<'PY'
import hashlib, json, pathlib, sys
hosts, cli, store, *folders = sys.argv[1:]
hosts = pathlib.Path(hosts)
ids = ["".join(chr(97 + int(c, 16)) for c in hashlib.sha256(f.encode()).hexdigest()[:32]) for f in folders if f]
origins = [f"chrome-extension://{i}/" for i in ids + [store] if i]
for name in ("org.momban.host", "org.curfew.host"):
    try: origins += json.loads((hosts / f"{name}.json").read_text())["allowed_origins"]
    except (OSError, ValueError, KeyError): pass
(hosts / "org.momban.host.json").write_text(json.dumps({
    "name": "org.momban.host", "description": "Momban: Nachtruhe and browser limits", "path": cli, "type": "stdio",
    "allowed_origins": list(dict.fromkeys(origins))}, indent=2) + "\n")
PY
done

migrate_stop_old
migrate_data
cat > "$NEW_PL.new" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>org.momban.agent</string>
<key>ProgramArguments</key><array><string>$NEW_APP/Contents/MacOS/Momban</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ThrottleInterval</key><integer>5</integer>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>ProcessType</key><string>Interactive</string>
<key>StandardErrorPath</key><string>$HOME/Library/Logs/momban.log</string>
</dict></plist>
PL
put_agent "$NEW_PL.new" "$OLD_PL" "$NEW_PL"
boot_in "$NEW_PL"
migrate_finish

git config core.hooksPath .githooks 2>/dev/null || true
[ -d extension/build ] || sh extension/scripts/deploy.sh
echo "installed; $("$NEW_CLI" status | head -1)"
