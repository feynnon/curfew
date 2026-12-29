#!/bin/bash
# Until 2026-12-29 the app was called curfew. scripts/install.sh uses the functions here to carry over an
# installation under the old name: settings, waiting changes, state, usage and log.
#
#   scripts/migrate.sh back     # the other way: puts the old app back, with today's data
#
# What holds at every moment, also when the script is killed (then just run it again):
# - The old lock runs until everything for the new one is in place, by day only. Between the two lies only the stop
#   and the start, and a small watcher in a process group of its own starts a lock if the script dies right there.
# - If the new one doesn't start and stay up, the old one comes back.
# - The folder changes its name in one step, and the other name stays as a link to it. Whichever app starts, it
#   finds today's settings, never none: with none it would start with the defaults.
# - There is one LaunchAgent, so a login in between starts one lock, not two and not none.
DATA="${HOME:?}/Library/Application Support"
OLD_APP="${HOME:?}/Applications/Curfew.app";  OLD_CLI="${HOME:?}/.local/bin/curfew"
NEW_APP="${HOME:?}/Applications/Momban.app";  NEW_CLI="${HOME:?}/.local/bin/momban"
OLD_PL="${HOME:?}/Library/LaunchAgents/org.curfew.agent.plist"
NEW_PL="${HOME:?}/Library/LaunchAgents/org.momban.agent.plist"
KEPT="${HOME:?}/Library/Application Support/momban-before-rename"  # the old app, its command and its LaunchAgent, for the way back
MIGRATING=   # an old installation was found
ARMED=       # the move has begun: from now on a failure puts the old app back
WATCH="${MIGRATE_WATCH:-12}"  # seconds the new app must stay up: more than launchd's ThrottleInterval of 5 and a start (tests: less)
unset MOMBAN_DIR CURFEW_DIR

stop() { echo "$*" >&2; exit 3; }
pids() { pgrep -U "$(id -u)" -f "$1/Contents/MacOS/"; }
runs() { pids "$1" >/dev/null; }
loaded() { launchctl print "gui/$(id -u)/$1" >/dev/null 2>&1; }
folder() { [ -d "$DATA/$1" ] && [ ! -L "$DATA/$1" ]; }  # a real one, not the link
forwards() { grep -q 'exec .*/momban"' "$OLD_CLI" 2>/dev/null; }
starts() {  # how often the app has started so far, from its log
  local f="$DATA/momban/events.ndjson"; [ -e "$f" ] || f="$DATA/curfew/events.ndjson"
  grep -c agent_start "$f" 2>/dev/null || [ -e "$f" ] || echo 0
}

boot_out() {  # LABEL APP: returns when the lock is really gone
  local i; launchctl bootout "gui/$(id -u)/$1" 2>/dev/null
  for i in {1..50}; do loaded "$1" || runs "$2" || return 0; sleep 0.2; done
  echo "$1 does not stop" >&2; return 1
}
boot_in() {  # PLIST: right after a bootout macOS may refuse for a moment
  local i label; label=$(plutil -extract Label raw "$1")
  for i in {1..5}; do launchctl bootstrap "gui/$(id -u)" "$1" 2>/dev/null && return 0; ! loaded "$label" || return 0; sleep 1; done
  launchctl bootstrap "gui/$(id -u)" "$1"
}
put_agent() {  # FILE FROM TO: FILE becomes the LaunchAgent TO in place of FROM, with one of them there at any time
  if [ -e "$2" ]; then mv -f "$1" "$2" && mv -f "$2" "$3"; else mv -f "$1" "$3"; fi
}
rename_data() {  # FROM TO: the folder FROM is called TO, and FROM is a link to it. Both change in one step.
  folder "$1" || return 0
  if folder "$2"; then rmdir "${DATA:?}/${2:?}" || return 1; fi  # only ever an empty one
  ln -sfn "$2" "$DATA/$2" || return 1     # a link to itself until the swap, then the right one
  python3 -c '
import ctypes, os, sys
c = ctypes.CDLL(None, use_errno=True)
if c.renamex_np(os.fsencode(sys.argv[1]), os.fsencode(sys.argv[2]), 2):  # 2: RENAME_SWAP
    sys.exit("cannot rename the data folder: " + os.strerror(ctypes.get_errno()))' "$DATA/$1" "$DATA/$2" && return 0
  ln -sfn "$1" "$DATA/$2"; return 1       # both names still lead to the data
}
watcher_start() {  # its own process group: whoever kills this script with all its children leaves it alive
  set -m; nohup "${BASH_SOURCE[0]}" watch $$ "$HOME" </dev/null >/dev/null 2>&1 & set +m
}
watcher() {  # PID: once that script is gone, however it ended, a lock must be there
  local p
  while kill -0 "$1" 2>/dev/null; do sleep 0.3; done
  sleep 0.5; ! loaded org.momban.agent && ! loaded org.curfew.agent || return 0
  if [ ! -e "$NEW_APP" ] && [ -e "$NEW_APP.old" ]; then mv "$NEW_APP.old" "$NEW_APP"; fi  # died between two renames of install.sh
  for p in "$NEW_PL" "$OLD_PL"; do if [ -e "$p" ]; then boot_in "$p"; return; fi; done
}
watcher_wait() {  # the one of a killed run first finishes its work; the one of a running install means: not now
  local i; for i in {1..50}; do pgrep -f "migrate.sh watch [0-9]+ $HOME\$" >/dev/null || return 0; sleep 0.2; done
  stop "Another installation is still running. Nothing was changed."
}
by_day() {  # CLI FOLDER: no night runs, and the next one is at least 15 minutes away
  MOMBAN_DIR="$DATA/$2" "$1" status --json | python3 -c '
import json, sys
s = json.load(sys.stdin)
sys.exit(0 if s["phase"] == "off" or s["phase"] == "free" and "night_until" not in s and s["seconds_left"] >= 900 else 1)'
}

# --- the steps of install.sh, in this order. Without an old installation they do nothing.

migrate_check() {  # BUILT_CLI: may it move now? Changes nothing.
  watcher_wait
  if [ -e "$OLD_PL" ] || [ -e "$OLD_APP" ] || folder curfew || { [ -e "$OLD_CLI" ] && ! forwards; }; then MIGRATING=1; else return 0; fi
  if folder curfew && folder momban && [ -n "$(ls -A "$DATA/momban")" ]; then
    stop "There are two data folders, curfew and momban, in $DATA. Which one counts? Nothing was changed, the old lock keeps running."
  fi
  if loaded org.curfew.agent || runs "$OLD_APP"; then
    by_day "$1" "$(folder curfew && echo curfew || echo momban)" || stop "Not now: a night runs or begins soon. Nothing was changed, the old lock keeps running. Run this again by day."
  fi  # without a running lock there is none to interrupt: a move that stopped halfway goes on at any time
}
migrate_data() {  # the old lock keeps running: under either name it reads and writes the same data
  [ -n "$MIGRATING" ] || return 0
  local before after
  mkdir -p "$KEPT"
  if grep -q org.curfew.agent "$OLD_PL" 2>/dev/null; then cp "$OLD_PL" "$KEPT/"; fi
  if [ -e "$OLD_CLI" ] && ! forwards; then cp -p "$OLD_CLI" "$KEPT/"; fi
  ARMED=1; trap migrate_failed EXIT; trap 'exit 130' INT TERM HUP
  before=$("$NEW_CLI" config; cat "$DATA/curfew/state.json" 2>/dev/null || true)
  rename_data curfew momban || exit 1
  after=$("$NEW_CLI" config; cat "$DATA/momban/state.json" 2>/dev/null || true)
  [ "$before" = "$after" ] || { echo "the settings differ after the move" >&2; exit 1; }
}
migrate_stop_old() {
  [ -n "$MIGRATING" ] || return 0
  boot_out org.curfew.agent "$OLD_APP" || exit 1
  STARTS=$(starts)
  if [ -e "$HOME/Library/Logs/curfew.log" ] && [ ! -e "$HOME/Library/Logs/momban.log" ]; then mv "$HOME/Library/Logs/curfew.log" "$HOME/Library/Logs/momban.log"; fi
}
migrate_finish() {  # the new lock must have started and stay up before the old one goes
  [ -n "$MIGRATING" ] || return 0
  local i pid
  for i in {1..75}; do [ "$(starts)" -le "$STARTS" ] || break; sleep 0.2; done
  pid=$(pids "$NEW_APP" || true)
  for ((i = 0; i <= WATCH; i++)); do
    if [ -z "$pid" ] || [ "$(pids "$NEW_APP" || true)" != "$pid" ] || [ "$(starts)" -ne $((STARTS + 1)) ]; then echo "the new app does not start, or does not stay up" >&2; exit 1; fi
    sleep 1
  done
  ARMED=
  # Agents and Chrome still call the old command: same answers, same exit codes.
  printf '#!/bin/sh\n# curfew is called momban now.\nexec "%s" "$@"\n' "$NEW_CLI" > "$OLD_CLI.new"
  chmod 755 "$OLD_CLI.new"; mv -f "$OLD_CLI.new" "$OLD_CLI"
  if [ -e "$OLD_APP" ]; then  # one may be kept already, if the old install.sh ran again or a way back was killed: the last used counts
    rm -rf "${HOME:?}/Library/Application Support/momban-before-rename/Curfew.app"
    mv "$OLD_APP" "$KEPT/"
  fi
  echo "moved from curfew to Momban; the old app is kept in $KEPT"
}
migrate_failed() {
  local code=$?; trap - EXIT INT TERM HUP
  [ -n "$ARMED" ] || exit "$code"
  echo "The new app did not take over. Putting the old one back." >&2
  migrate_back; exit $((code ? code : 1))
}
migrate_back() {
  set +e
  local i b ok=
  rename_data momban curfew
  rm -rf "${HOME:?}/Applications/Curfew.app.new"
  [ -e "$OLD_APP" ] || { cp -R "$KEPT/Curfew.app" "$OLD_APP.new" && mv "$OLD_APP.new" "$OLD_APP"; }
  if [ -e "$KEPT/curfew" ]; then cp -p "$KEPT/curfew" "$OLD_CLI.new" && mv -f "$OLD_CLI.new" "$OLD_CLI"; fi
  if [ -e "$KEPT/org.curfew.agent.plist" ]; then cp "$KEPT/org.curfew.agent.plist" "$OLD_PL.new" && put_agent "$OLD_PL.new" "$NEW_PL" "$OLD_PL"; fi
  boot_out org.momban.agent "$NEW_APP" || return 1
  # Failed before the old lock was stopped, or a way back killed after it was started: then it just goes on.
  if ! loaded org.curfew.agent || ! runs "$OLD_APP"; then boot_out org.curfew.agent "$OLD_APP"; boot_in "$OLD_PL"; fi
  for i in {1..50}; do if runs "$OLD_APP"; then ok=1; break; fi; sleep 0.2; done
  if [ -z "$ok" ]; then
    echo "NO LOCK IS RUNNING. The data is safe in $DATA/curfew. Start the old app: launchctl bootstrap gui/$(id -u) \"$OLD_PL\"" >&2; return 1
  fi
  rm -f "${HOME:?}/.local/bin/momban"
  for b in "Google/Chrome" "Google/Chrome Beta" "Chromium"; do rm -f "${DATA:?}/$b/NativeMessagingHosts/org.momban.host.json"; done
  rm -f "${HOME:?}/Library/LaunchAgents/org.momban.agent.plist.new"
  rm -rf "${HOME:?}/Applications/Momban.app" "${HOME:?}/Applications/Momban.app.new" "${HOME:?}/Applications/Momban.app.old"
  rm -rf "${HOME:?}/Library/Application Support/momban-before-rename"
  echo "The old app runs again, with the data as it is now."
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  if [ "${1:-}" = watch ]; then watcher "$2"; exit; fi
  [ "${1:-}" = back ] || { sed -n '2,6p' "$0" | cut -c3-; exit 2; }
  watcher_wait
  [ -e "$KEPT/org.curfew.agent.plist" ] && [ -e "$KEPT/curfew" ] && { [ -e "$KEPT/Curfew.app" ] || [ -e "$OLD_APP" ]; } || stop "There is no old app to go back to in $KEPT."
  if loaded org.momban.agent || runs "$NEW_APP"; then by_day "$NEW_CLI" momban || stop "Not now: a night runs or begins soon. Nothing was changed. Run this again by day."; fi
  watcher_start; migrate_back
fi
