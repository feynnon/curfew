#!/bin/bash
# Installs Momban for the current user: ~/Applications/Momban.app, ~/.local/bin/momban, a LaunchAgent that keeps the app running.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -d build/Momban.app ] || scripts/build.sh
DEST="$HOME/Applications/Momban.app"
PL="$HOME/Library/LaunchAgents/org.momban.agent.plist"
launchctl bootout "gui/$(id -u)/org.momban.agent" 2>/dev/null || true
mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
rm -rf "$DEST"; cp -R build/Momban.app "$DEST"
install -m 755 build/momban "$HOME/.local/bin/momban"
cat > "$PL" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>org.momban.agent</string>
<key>ProgramArguments</key><array><string>$DEST/Contents/MacOS/Momban</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ThrottleInterval</key><integer>5</integer>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>ProcessType</key><string>Interactive</string>
<key>StandardErrorPath</key><string>$HOME/Library/Logs/momban.log</string>
</dict></plist>
PL
launchctl bootstrap "gui/$(id -u)" "$PL"

# Chrome extension (extension/): native messaging host = the Momban CLI. Allowed: the unpacked dev
# install (id = hash of its folder; the old feed-limit path still points here via a symlink) and the
# Web Store id once there is one (MOMBAN_STORE_EXT_ID).
ext_id() { python3 -c 'import hashlib,sys; print("".join(chr(97+int(c,16)) for c in hashlib.sha256(sys.argv[1].encode()).hexdigest()[:32]))' "$1"; }
ORIGINS="\"chrome-extension://$(ext_id "$PWD/extension/build")/\""
LEGACY="$HOME/PycharmProjects/linkedin-feed-limit/extension"
[ -e "$LEGACY" ] && ORIGINS="$ORIGINS, \"chrome-extension://$(ext_id "$LEGACY")/\""
[ -n "${MOMBAN_STORE_EXT_ID:-}" ] && ORIGINS="$ORIGINS, \"chrome-extension://$MOMBAN_STORE_EXT_ID/\""
for browser in "Google/Chrome" "Google/Chrome Beta" "Chromium"; do
  dir="$HOME/Library/Application Support/$browser"
  [ -d "$dir" ] || continue
  mkdir -p "$dir/NativeMessagingHosts"
  cat > "$dir/NativeMessagingHosts/org.momban.host.json" <<NMH
{
  "name": "org.momban.host",
  "description": "Momban: Nachtruhe and browser limits",
  "path": "$HOME/.local/bin/momban",
  "type": "stdio",
  "allowed_origins": [$ORIGINS]
}
NMH
done
git config core.hooksPath .githooks 2>/dev/null || true
[ -d extension/build ] || sh extension/scripts/deploy.sh
echo "installed; $("$HOME/.local/bin/momban" status | head -1)"
