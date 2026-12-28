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
echo "installed; $("$HOME/.local/bin/curfew" status | head -1)"
