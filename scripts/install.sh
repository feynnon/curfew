#!/bin/bash
# Installs curfew for the current user: ~/Applications/Curfew.app, ~/.local/bin/curfew, a LaunchAgent that keeps the app running.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -d build/Curfew.app ] || scripts/build.sh
DEST="$HOME/Applications/Curfew.app"
PL="$HOME/Library/LaunchAgents/org.curfew.agent.plist"
launchctl bootout "gui/$(id -u)/org.curfew.agent" 2>/dev/null || true
mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
rm -rf "$DEST"; cp -R build/Curfew.app "$DEST"
install -m 755 build/curfew "$HOME/.local/bin/curfew"
cat > "$PL" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>org.curfew.agent</string>
<key>ProgramArguments</key><array><string>$DEST/Contents/MacOS/Curfew</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ThrottleInterval</key><integer>5</integer>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>ProcessType</key><string>Interactive</string>
<key>StandardErrorPath</key><string>$HOME/Library/Logs/curfew.log</string>
</dict></plist>
PL
launchctl bootstrap "gui/$(id -u)" "$PL"

# Chrome extension (extension/): native messaging host = the curfew CLI. Allowed: the unpacked dev
# install (id = hash of its folder; the old feed-limit path still points here via a symlink) and the
# Web Store id once there is one (CURFEW_STORE_EXT_ID).
ext_id() { python3 -c 'import hashlib,sys; print("".join(chr(97+int(c,16)) for c in hashlib.sha256(sys.argv[1].encode()).hexdigest()[:32]))' "$1"; }
ORIGINS="\"chrome-extension://$(ext_id "$PWD/extension/build")/\""
LEGACY="$HOME/PycharmProjects/linkedin-feed-limit/extension"
[ -e "$LEGACY" ] && ORIGINS="$ORIGINS, \"chrome-extension://$(ext_id "$LEGACY")/\""
[ -n "${CURFEW_STORE_EXT_ID:-}" ] && ORIGINS="$ORIGINS, \"chrome-extension://$CURFEW_STORE_EXT_ID/\""
for browser in "Google/Chrome" "Google/Chrome Beta" "Chromium"; do
  dir="$HOME/Library/Application Support/$browser"
  [ -d "$dir" ] || continue
  mkdir -p "$dir/NativeMessagingHosts"
  cat > "$dir/NativeMessagingHosts/org.curfew.host.json" <<NMH
{
  "name": "org.curfew.host",
  "description": "curfew: Nachtruhe and browser limits",
  "path": "$HOME/.local/bin/curfew",
  "type": "stdio",
  "allowed_origins": [$ORIGINS]
}
NMH
done
git config core.hooksPath .githooks 2>/dev/null || true
[ -d extension/build ] || sh extension/scripts/deploy.sh
echo "installed; $("$HOME/.local/bin/curfew" status | head -1)"
