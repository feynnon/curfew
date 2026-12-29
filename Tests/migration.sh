#!/bin/bash
# From curfew to Momban with scripts/install.sh, in throwaway homes: settings, a waiting change, a used +5, usage
# and log move along; never two locks, never none, whatever fails and wherever it is killed.
# Nothing real is touched and no app is started: launchctl is a stand-in, and it starts a plain script that
# behaves like the app and is given the app's path. Only the command is real, build/momban.
set -uo pipefail
cd "$(dirname "$0")/.."
REAL=$(command -v python3); T=$(mktemp -d); mkdir -p "$T/bin" "$T/build/Momban.app/Contents/MacOS"
export TMP_ROOT="$T" PATH="$T/bin:$PATH" MIGRATE_WATCH=1; unset MOMBAN_DIR CURFEW_DIR
failed=0; n=0
check() { n=$((n + 1)); if [ "$2" != "$3" ]; then failed=1; echo "FAIL $CASE: $1: \"$2\", want \"$3\""; fi; }
stop_all() { pkill -f "migrate.sh watch [0-9]+ $T/"; pkill -f "$T/keeper"; pkill -f "$T/stand-in"; true; }
cleanup() { stop_all; rm -rf "${T:?}"; }
trap cleanup EXIT

echo "not an app" > "$T/build/Momban.app/Contents/MacOS/Momban"; cp build/momban "$T/build/"

cat > "$T/stand-in" <<'A'
#!/bin/bash
# Starts like the app whose path it is given, on the data folder of that app's name.
[ -e "$1" ] || { echo "$1 is not there" >> "$TMP_ROOT/broken"; exit 1; }
case $1 in *Curfew) name=curfew;; *) name=momban;; esac
d="$HOME/Library/Application Support/$name"
[ -e "$d/config.json" ] || [ -e "$TMP_ROOT/fresh" ] || echo "$name started without settings" >> "$TMP_ROOT/broken"
mkdir -p "$d"; echo '{"event":"agent_start"}' >> "$d/events.ndjson"
[ ! -e "$TMP_ROOT/crash-$name" ] || { sleep "$(cat "$TMP_ROOT/crash-$name")"; exit 1; }
while :; do sleep 0.5; done
A
cat > "$T/keeper" <<'A'
#!/bin/bash
# KeepAlive with a ThrottleInterval of 5 seconds
while :; do "$TMP_ROOT/stand-in" "$APP"; sleep 5; done  # not an argument, or pgrep takes the keeper for the app
A
cat > "$T/bin/launchctl" <<'A'
#!/bin/bash
die() { [ "$(cat "$TMP_ROOT/die" 2>/dev/null)" != "$1" ] || { rm "$TMP_ROOT/die"; kill -9 $PPID; exit; }; }
label=${2##*/}; mkdir -p "$HOME/agents"
[ "$1" != bootstrap ] || label=$(plutil -extract Label raw "$3")
pid="$HOME/agents/$label"
case $1 in
  print) [ -e "$pid" ];;
  bootout) [ -e "$pid" ] || exit 3; k=$(cat "$pid"); rm "$pid"; c=$(pgrep -P "$k"); kill "$k" $c 2>/dev/null; die "stopped-$label";;
  bootstrap)
    [ "$label" != org.momban.agent ] || die before-start
    [ ! -e "$TMP_ROOT/refuse-$label" ] && [ ! -e "$pid" ] || exit 5
    ! pgrep -f "$TMP_ROOT/stand-in $HOME/Applications/[CM]" >/dev/null || echo "two locks" >> "$TMP_ROOT/broken"
    APP=$(plutil -extract ProgramArguments.0 raw "$3") nohup "$TMP_ROOT/keeper" >/dev/null 2>&1 & echo $! > "$pid"
    die "started-$label";;
esac
A
cat > "$T/bin/python3" <<A
#!/bin/bash
case "\$*" in *renamex_np*)
  [ ! -e "$T/no-rename" ] || exit 1
  "$REAL" "\$@" || exit 1; [ "\$(cat "$T/die" 2>/dev/null)" != renamed ] || { rm "$T/die"; kill -9 \$PPID; }; exit 0;;
esac
exec "$REAL" "\$@"
A
cat > "$T/bin/mv" <<A
#!/bin/bash
/bin/mv "\$@" || exit 1
case "\${@: -1}" in *org.curfew.agent.plist) [ "\$(cat "$T/die" 2>/dev/null)" != agent ] || { rm "$T/die"; kill -9 \$PPID; };; esac
exit 0
A
chmod +x "$T/bin/"* "$T/stand-in" "$T/keeper"

hm() { date -v "$1" +%H:%M; }
new_home() {  # CASE [START END]: an empty home; with an old installation unless CASE is "fresh"
  stop_all; CASE=$1; H="$T/homes/$1"
  # Swift asks CFFIXED_USER_HOME, not HOME: with only HOME set, the command would work on the real data folder.
  export HOME="$H" CFFIXED_USER_HOME="$H"
  rm -f "${T:?}"/{broken,die,crash-*,refuse-*,no-rename,fresh}
  S="$H/Library/Application Support"; mkdir -p "$S/Google/Chrome/NativeMessagingHosts" "$H/Library/LaunchAgents" "$H/Library/Logs" "$H/.local/bin" "$H/Applications"
  [ "$1" != fresh ] || { touch "$T/fresh"; return; }
  mkdir -p "$S/curfew/backup" "$H/Applications/Curfew.app/Contents/MacOS"; echo x > "$S/curfew/backup/x"
  cat > "$S/curfew/config.json" <<C
{"enabled": true, "start": "${2:-$(hm +5H)}", "end": "${3:-$(hm +10H)}", "words": 412, "freeMinutes": 20, "warnMinutes": 2, "extendMinutes": 5, "extendWindowMinutes": 5, "dimSeconds": 60, "youtubeMinutes": 33,
 "pending": [{"field": "words", "value": "100", "effectiveAt": "$(date -u -v +20H +%Y-%m-%dT%H:%M:%SZ)"}]}
C
  echo "{\"extendedNight\": \"$(date -v +3M +%Y-%m-%d)\"}" > "$S/curfew/state.json"
  echo "{\"day\": \"$(date +%Y-%m-%d)\", \"youtubeUsedMs\": 1234567, \"linkedinUsedMs\": 5, \"linkedinPosts\": 6, \"linkedinPaused\": false, \"problems\": []}" > "$S/curfew/browser.json"
  echo '{"event":"first"}' > "$S/curfew/events.ndjson"; echo "old line" > "$H/Library/Logs/curfew.log"
  echo "not an app" > "$H/Applications/Curfew.app/Contents/MacOS/Curfew"
  printf '#!/bin/sh\necho old command\n' > "$H/.local/bin/curfew"; chmod +x "$H/.local/bin/curfew"
  echo "{\"name\": \"org.curfew.host\", \"path\": \"$H/.local/bin/curfew\", \"type\": \"stdio\", \"allowed_origins\": [\"chrome-extension://before/\"]}" > "$S/Google/Chrome/NativeMessagingHosts/org.curfew.host.json"
  cat > "$H/Library/LaunchAgents/org.curfew.agent.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>Label</key><string>org.curfew.agent</string>
<key>ProgramArguments</key><array><string>$H/Applications/Curfew.app/Contents/MacOS/Curfew</string></array></dict></plist>
P
  data curfew > "$T/before"; login
}
login() {  # what macOS does with the LaunchAgents
  local p; for p in "$H/Library/LaunchAgents/"*.plist; do launchctl bootstrap gui/0 "$p"; done
}
data() { (cd "$S/$1" && cat config.json state.json browser.json backup/x && head -1 events.ndjson); }
# [CM]: so that one pgrep never finds another one looking for the same
running() { pgrep -fl "$T/stand-in $H/Applications/[CM]" | sed 's/.*\///' | tr '\n' ' '; }
install_() { MOMBAN_BUILD="$T/build" bash -c 'scripts/install.sh; exit $?' > "$T/out" 2>&1; code=$?; }
agents() { ls "$H/Library/LaunchAgents" | tr '\n' ' '; }
same_data() { check "data" "$(data "$1")" "$(cat "$T/before")"; }
moved() {
  check "exit code ($(tail -2 "$T/out"))" "$code" 0
  check "lock" "$(running)" "Momban "; check "LaunchAgents" "$(agents)" "org.momban.agent.plist "
  same_data momban; check "the old name leads to the data" "$(readlink "$S/curfew")" momban
  check "apps" "$(ls "$H/Applications")" Momban.app; check "nothing went wrong on the way" "$(cat "$T/broken" 2>/dev/null)" ""
  check "kept for the way back" "$(ls "$S/momban-before-rename" | tr '\n' ' ')" "Curfew.app curfew org.curfew.agent.plist "
}
unmoved() {  # the old lock runs, everything is as it was
  check "lock" "$(running)" "Curfew "; check "LaunchAgents" "$(agents)" "org.curfew.agent.plist "
  same_data curfew; check "apps" "$(ls "$H/Applications")" Curfew.app; check "commands" "$(ls "$H/.local/bin")" curfew
  check "old command" "$(curfew_)" "old command"; check "a real folder" "$([ -L "$S/curfew" ] && echo link)" ""
  check "nothing went wrong on the way" "$(cat "$T/broken" 2>/dev/null)" ""
}
lock_again() {  # [NAME]: killed without a lock running: one is back within seconds, without anyone doing anything
  local i r; for i in {1..40}; do r=$(running); [ -z "$r" ] || break; sleep 0.2; done
  if [ -n "${1:-}" ]; then check "a lock is back" "$r" "$1 "; else check "a lock is back" "$(wc -w <<<"$r" | tr -d ' ')" 1; fi
}
curfew_() { "$H/.local/bin/curfew" "$@"; }
momban_() { "$H/.local/bin/momban" "$@"; }
set_start() { python3 - "$S/momban/config.json" "$1" <<'P'
import json, sys
c = json.load(open(sys.argv[1])); c["start"] = sys.argv[2]; json.dump(c, open(sys.argv[1], "w"), indent=2)
P
}

new_home move; MIGRATE_WATCH= install_; moved  # once with the real time
check "log" "$(cat "$H/Library/Logs/momban.log")" "old line"
keys() { python3 -c 'import json,sys; d=json.load(sys.stdin); d.pop("seconds_left"); print(d)'; }
check "curfew status --json" "$(curfew_ status --json | keys)" "$(momban_ status --json | keys)"
check "the waiting change still waits" "$(curfew_ status --json | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["pending"][0]["field"], d["pending"][0]["value"])')" "words 100"
curfew_ unlock >/dev/null; check "curfew unlock refuses with" "$?" 3
curfew_ nonsense >/dev/null; check "curfew nonsense ends with" "$?" 2
host="$S/Google/Chrome/NativeMessagingHosts"
check "Chrome host" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["path"], "chrome-extension://before/" in d["allowed_origins"], len(d["allowed_origins"]) > 1)' "$host/org.momban.host.json")" "$H/.local/bin/momban True True"
for name in momban curfew; do  # Chrome asks under either name
  check "Chrome asks $name" "$(python3 -c 'import json,struct,subprocess,sys
m = b"{\"type\":\"sync\"}"; o = subprocess.run([json.load(open(sys.argv[1]))["path"], "chrome-extension://before/"], input=struct.pack("<I", len(m)) + m, capture_output=True).stdout
print(json.loads(o[4:])["limits"])' "$host/org.$name.host.json")" "{'ytMaxMinutes': 33}"
done
check "doctor sees no old installation" "$(momban_ doctor | grep -c 'alte Installation')" 0
data momban > "$T/before"; install_; moved  # a second time

CASE=back; momban_ set words 500 >/dev/null; set_start "$(hm +3M)"
momban_ extend > "$T/out"; code=$?; check "+5 minutes stay used ($(cat "$T/out"))" "$code" 3
scripts/migrate.sh back >/dev/null 2>&1; check "no way back shortly before a night" "$? $(running)" "3 Momban "
set_start "$(hm +5H)"; data momban > "$T/before"
scripts/migrate.sh back > "$T/out" 2>&1; code=$?; check "back ($(cat "$T/out"))" "$code" 0; unmoved
check "a change made meanwhile is still there" "$(grep -c '"words": 500' "$S/curfew/config.json")" 1
check "Chrome hosts" "$(ls "$host")" org.curfew.host.json
CASE=again; install_; moved
data momban > "$T/before"; echo started-org.curfew.agent > "$T/die"; scripts/migrate.sh back >/dev/null 2>&1
CASE=back-killed; check "killed late: the old app is there twice" "$(ls -d "$S/momban-before-rename/Curfew.app" "$H/Applications/Curfew.app" 2>/dev/null | wc -l | tr -d ' ')" 2
echo newer > "$H/Applications/Curfew.app/newer"; install_; moved
check "the last used old app is the one kept" "$(cat "$S/momban-before-rename/Curfew.app/newer")" newer
check "agents see the lock running" "$(curfew_ status --json | grep -c '"agent_running":true')" 1
echo stopped-org.momban.agent > "$T/die"; scripts/migrate.sh back >/dev/null 2>&1; CASE=back-killed-early; lock_again Curfew
scripts/migrate.sh back > "$T/out" 2>&1; code=$?; check "back, a second time ($(cat "$T/out"))" "$code" 0; unmoved
CASE=old-installer; install_; moved  # then someone runs the old install.sh from another branch
cp -R "$S/momban-before-rename/Curfew.app" "$H/Applications/"; cp "$S/momban-before-rename/curfew" "$H/.local/bin/"; cp "$S/momban-before-rename/org.curfew.agent.plist" "$H/Library/LaunchAgents/"
launchctl bootstrap gui/0 "$H/Library/LaunchAgents/org.curfew.agent.plist"; sleep 0.3; check "two locks, as expected" "$(cat "$T/broken")" "two locks"; rm "$T/broken"
install_; moved

new_home night "$(hm -1H)" "$(hm +5H)"; install_; check "exit code" "$code" 3; unmoved
new_home soon "$(hm +10M)" "$(hm +8H)"; install_; check "exit code" "$code" 3; unmoved
new_home screen-free "$(hm -2H)" "$(hm +5H)"; sed -i '' "s/{\"enabled\"/{\"screenEnd\": \"$(hm -1H)\", \"enabled\"/" "$S/curfew/config.json"; data curfew > "$T/before"
install_; check "exit code" "$code" 3; unmoved
new_home two-folders; mkdir "$S/momban"; echo '{}' > "$S/momban/config.json"; install_; check "exit code" "$code" 3; unmoved
new_home crash; echo 0 > "$T/crash-momban"; install_; check "exit code" "$code" 1; unmoved
new_home crash-late; echo 4 > "$T/crash-momban"; MIGRATE_WATCH= install_; check "exit code" "$code" 1; unmoved
new_home refused; touch "$T/refuse-org.momban.agent"; install_; check "failed" "$((code != 0))" 1; unmoved
new_home no-rename; touch "$T/no-rename"; install_; check "exit code" "$code" 1; unmoved

for at in renamed stopped-org.curfew.agent agent before-start started-org.momban.agent; do for then in install login; do  # killed halfway, then run again
  new_home "killed-$at-$then"; echo "$at" > "$T/die"; install_; check "killed" "$code" 137
  for name in curfew momban; do [ ! -e "$S/$name/config.json" ] || same_data $name; done
  check "LaunchAgents" "$(ls "$H/Library/LaunchAgents/"*.plist | wc -l | tr -d ' ')" 1
  if [ $then = login ]; then  # a lock comes back by itself, then the Mac restarts
    lock_again; sleep 1; stop_all; rm -f "${H:?}/agents/"*; sleep 0.3; login; sleep 0.5; check "locks after a login" "$(running | wc -w | tr -d ' ')" 1
  fi
  install_; moved
done; done

new_home update; install_; for at in stopped-org.momban.agent before-start; do  # an ordinary update, killed
  echo "$at" > "$T/die"; install_; check "killed" "$code" 137; lock_again Momban
done; install_; moved

new_home fresh; install_; check "exit code ($(tail -2 "$T/out"))" "$code" 0; check "lock" "$(running)" "Momban "
check "no trace of the old name" "$(find "$H" -iname '*curfew*' -o -name '*before-rename')" ""

echo "migration: $n checks, $([ $failed -eq 0 ] && echo all passed || echo FAILED)"
exit $failed
