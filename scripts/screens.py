#!/usr/bin/env python3
"""Takes a picture of every state of the real app on a hidden backstage display.

    backstage up                         # once (~/PycharmProjects/backstage, or $BACKSTAGE)
    scripts/build.sh
    scripts/screens.py OUT [STATE ...]   # all states, or only the named ones

Runs its own copy of the app with its own data folder and a made-up clock; the installed
Momban is never touched. Each app is stopped by its own process id.
"""
import json, os, pathlib, shutil, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = pathlib.Path(os.environ.get("MOMBAN_APP", ROOT / "build/Momban.app"))
RUN = pathlib.Path.home() / ".backstage/run"
BACKSTAGE = pathlib.Path(os.environ.get("BACKSTAGE", pathlib.Path.home() / "PycharmProjects/backstage")) / "backstage"
DAY = "2026-12-28"
BASE = {"enabled": True, "start": "21:45", "end": "06:00", "words": 40, "freeMinutes": 30, "warnMinutes": 30,
        "extendMinutes": 5, "extendWindowMinutes": 5, "dimSeconds": 60, "pending": []}


def iso(hms, day=DAY):
    """A local time as ISO 8601 in UTC, which is what the app reads."""
    t = time.mktime(time.strptime(f"{day} {hms}", "%Y-%m-%d %H:%M:%S"))
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(t))


NEXT = "2026-12-29"
# name: clock, config, state, extra arguments, keys to type ({0} = first word …), what to photograph
STATES = {
    "pill-30": dict(now="21:16:55"),
    "pill-5": dict(now="21:41:40"),
    "pill-1": dict(now="21:44:20"),
    "pill-extended": dict(now="21:42:10", state={"extendedNight": DAY}),
    "pill-unlocked": dict(now="22:40:10", state={"unlockUntil": iso("22:58:30")}),
    "pill-grace": dict(now="22:10:00", args=["--grace", "98"]),
    "menu-free": dict(now="14:03:00", args=["--show-menu"]),
    "menu-countdown": dict(now="21:41:40", args=["--show-menu"]),
    "menu-unlocked": dict(now="22:40:10", state={"unlockUntil": iso("22:58:30")}, args=["--show-menu"]),
    "menu-pending": dict(now="14:03:00", args=["--show-menu"], cfg={"pending": [
        {"field": "start", "value": "22:30", "effectiveAt": iso("14:01:00", NEXT)},
        {"field": "youtubeMinutes", "value": "90", "effectiveAt": iso("14:01:00", NEXT)}]}),
    "menu-off": dict(now="14:03:00", cfg={"enabled": False}, args=["--show-menu"]),
    "menu-screen-free": dict(now="23:50:00", cfg={"screenEnd": "23:30"}, args=["--show-menu"]),
    # the light alone, see-through, and next to it the pill of the same moment (…-pill.png);
    # design/dusk/pictures.mjs lays both over a made-up desktop
    "dusk-3": dict(now="21:41:50"),
    "dusk-1": dict(now="21:43:50"),
    "dusk-20s": dict(now="21:44:36"),
    "dusk-still": dict(now="21:44:36", args=["--reduce-motion"]),
    "dusk-contrast": dict(now="21:44:36", args=["--more-contrast"]),
    "lock": dict(now="22:10:00"),
    "lock-0300": dict(now="03:00:00", day=NEXT),
    "lock-screen-free": dict(now="22:10:00", cfg={"screenEnd": "23:30"}),
    "type-first": dict(now="22:10:00", keys="{0:2}"),
    "type-early": dict(now="22:10:00", cfg={"words": 40}, keys="{words:7} {7:2}"),
    "type-middle": dict(now="22:10:00", cfg={"words": 40}, keys="{words:17} {17:3}"),
    "type-wrong": dict(now="22:10:00", cfg={"words": 40}, keys="{words:17} {17:2}", then="#"),
    "type-late": dict(now="22:10:00", cfg={"words": 40}, keys="{words:32} {32:2}"),
    "type-long": dict(now="22:10:00", cfg={"words": 5000}, keys="{long}"),
    "type-last": dict(now="22:10:00", cfg={"words": 40}, keys="{words:39} {39:2}"),
    "type-still": dict(now="22:10:00", cfg={"words": 40}, args=["--reduce-motion"], keys="{words:17} {17:2}", then="#"),
}
if len(sys.argv) < 2:
    sys.exit(__doc__)


def windows(pid):
    src = """import CoreGraphics
let pid = Int(CommandLine.arguments[1])!
for w in CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]] where w["kCGWindowOwnerPID"] as? Int == pid {
  let b = w["kCGWindowBounds"] as! [String: Any]
  print(w["kCGWindowNumber"]!, w["kCGWindowLayer"]!, b["Width"]!, b["Height"]!)
}"""
    exe = pathlib.Path(tempfile.gettempdir()) / "momban-windows"
    if not exe.exists():
        f = exe.with_suffix(".swift"); f.write_text(src)
        subprocess.run(["swiftc", "-O", str(f), "-o", str(exe)], check=True)
    out = subprocess.run([str(exe), str(pid)], capture_output=True, text=True).stdout
    return [[float(x) for x in l.split()] for l in out.splitlines()]


def shoot(name, s, out):
    data = pathlib.Path(tempfile.mkdtemp(prefix="momban-shot-")); pid = None
    try:
        (data / "config.json").write_text(json.dumps(BASE | s.get("cfg", {})))
        (data / "state.json").write_text(json.dumps(s.get("state", {})))
        display = (RUN / "vdisplay.out").read_text().split("\n")[-2].split()[0]
        args = ["--test-display", display, "--fake-now", iso(s["now"], s.get("day", DAY)), "--data-dir", str(data)]
        env = [x for k, v in os.environ.items() if k.startswith("MOMBAN_TRY") for x in ("--env", f"{k}={v}")]
        subprocess.run(["open", "-n", "-g", *env, "-a", str(APP), "--args", *args, *s.get("args", []), *os.environ.get("MOMBAN_ARGS", "").split()], check=True)
        for _ in range(50):
            time.sleep(0.1)
            found = subprocess.run(["pgrep", "-f", str(data)], capture_output=True, text=True).stdout.split()
            if found: break
        pid = int(found[0])
        # A fresh app is in front for up to a second, even with `open -g`: hand the keyboard back at once.
        # No captured output: the guard keeps running and would hold the pipe open.
        subprocess.run([str(BACKSTAGE), "keep", str(pid)], check=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(float(s.get("wait", 3.5)))
        if "keys" in s:
            words = (data / "test-words").read_text().split()
            k = s["keys"]
            if k == "{long}":
                i = words.index("schmetterling"); k = "".join(words[:i]) + "schmett"
            elif k == "{0:2}": k = words[0][:2]
            else:
                n, c = [p.strip("{}").split(":") for p in k.split()]
                k = "".join(words[:int(n[1])]) + words[int(c[0])][:int(c[1])]
            (data / "test-keys").write_text(k); time.sleep(1.2)
            if "then" in s:
                (data / "test-keys").write_text(s["then"])
                for _ in range(200):
                    if not (data / "test-keys").exists(): break
                    time.sleep(0.01)
                time.sleep(0.06)
        f = out / f"{name}.png"
        if s.get("full"):
            subprocess.run([str(BACKSTAGE), "shot", str(f)], check=True, stdout=subprocess.DEVNULL)
        else:  # the largest window of the app without the menu-bar item
            mine = [w for w in windows(pid) if 40 < w[3] < ({"pill": 120, "menu": 900}.get(name.split("-")[0], 9999))]  # without the dusk behind them
            if not mine: sys.exit(f"{name}: no window. Is the hidden display still there? backstage up")
            w = max(mine, key=lambda w: w[2] * w[3])
            subprocess.run(["screencapture", "-x", "-o", "-l", str(int(w[0])), str(f)], check=True)
            if name.startswith("dusk"):
                pill = next(w for w in mine if w[3] < 120)
                subprocess.run(["screencapture", "-x", "-o", "-l", str(int(pill[0])), str(out / f"{name}-pill.png")], check=True)
        print(f)
    finally:
        if pid: os.kill(pid, 15)
        shutil.rmtree(data, ignore_errors=True)


out = pathlib.Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True)
for name in sys.argv[2:] or STATES:
    shoot(name, STATES[name], out)
