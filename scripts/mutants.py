#!/usr/bin/env python3
"""Do the tests have teeth? Breaks the real code on purpose, one place at a time and in a scratch copy, and wants every
break caught by the walk, the random inputs or the examples.

    scripts/mutants.py            # a few minutes; not part of a build
    scripts/mutants.py night      # only the ones with this word

Add a line when you add a rule. OLD must occur exactly once in the file.
"""
import concurrent.futures, pathlib, re, shutil, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
CORE, BROWSER = "Sources/Core/Core.swift", "Sources/Core/Browser.swift"
MUTANTS = [  # what is broken, file, OLD, NEW, who has to notice it alone: walk, random or everything together
    ("looser waits an hour less", CORE, "looseningDelay: TimeInterval = 24 * 3600", "looseningDelay: TimeInterval = 23 * 3600", ""),
    ("fewer words are stricter", CORE, "return n > o ? .tighter : .looser\n    case \"youtube", "return n < o ? .tighter : .looser\n    case \"youtube", "random"),
    ("a later start is stricter", CORE, "noonOffset(n) < noonOffset(o)", "noonOffset(n) > noonOffset(o)", "walk"),
    ("an earlier end is stricter", CORE, """noonOffset(n) > noonOffset(o) ? .tighter : .looser
    case "screenEnd\"""", """noonOffset(n) < noonOffset(o) ? .tighter : .looser
    case "screenEnd\"""", "walk"),
    ("times are compared from midnight", CORE, "(m - 720 + 1440) % 1440", "m", "random"),
    ("no night at all is stricter", CORE, "if endsNights(cfg, field: field, value: value) { kind = .looser }", "", ""),
    ("changes land in the night", CORE, "    case .free: break\n    default: return false", "    default: break", "walk"),
    ("changes never land", CORE, "    if due.isEmpty { return false }", "    if due.count >= 0 { return false }", "walk"),
    ("a free screen may be anywhere", CORE, "return into > 0 && into <= (e - s + 1440) % 1440", "return into > 0 || e > 0", "random"),
    ("+5 as often as you like", CORE, "if isExtended(state, n) { return .used }", "", "walk"),
    ("a used +5 is told by the date alone", CORE, "if let e = state.extendedEnd { return same(n, endedAt: e) }", "", "walk"),
    ("a lock by hand has no end", CORE, "if let e = state.manualLockEnd { return same(n, endedAt: e) ? m : nil }", "return m", "walk"),
    ("a lock by hand is told by 24 hours alone", CORE, "if let e = state.manualLockEnd { return same(n, endedAt: e) ? m : nil }", "", "walk"),
    ("two equal times are a night", CORE, "let e = parseHM(cfg.end), s != e else", "let e = parseHM(cfg.end) else", ""),
    ("a night in the gap lasts a day", CORE, "end = at(e, on: e > s ? day :", "end = at(e, on: at(e, on: day, cal) > start ? day :", ""),
    ("the clock change is ignored", CORE, "return cal.timeZone.nextDaylightSavingTimeTransition(after: d.addingTimeInterval(-4 * 3600)) ?? d", "return d", "random"),
    ("the unlock lasts all night", CORE, "return .unlocked(relockAt: min(u, screenOff), end: screenOff)", "return .unlocked(relockAt: screenOff, end: screenOff)", ""),
    ("the browser opens with the screen", BROWSER, "full.screenEnd = nil", "", "walk"),
    ("the browser opens after typing", BROWSER, "case .unlocked(_, let end): return end", "", "walk"),
    ("a bad value is the default", CORE, "let kept = copy?[key].flatMap(parse)", "let kept: T? = nil", "random"),
    ("a setting without a direction", CORE, 'case "words", "warnMinutes", "dimSeconds":', 'case "words", "warnMinutes":', "random"),
    ("a number without an end", CORE, 'ranges[field]?.contains($0) == true ? String($0) : nil', 'String($0)', "random"),
    ("typing is lost when saving fails", CORE, "if let u = unsaved, u.over == saved { return u.state }", "", "random"),
    ("what wasn't saved beats what was", CORE, "if let u = unsaved, u.over == saved {", "if let u = unsaved {", "random"),
    ("a damaged file is set aside every time", CORE, "(try? Data(contentsOf: dir.appendingPathComponent($0))) == old", "$0.isEmpty", ""),
    ("a number too large is a bad one", CORE, "n > most {", "n < 0 {", "random"),
    ("an updated program doesn't run", CORE, "return proc_name(pid,", "return false && proc_name(pid,", ""),
    ("Chrome's numbers are trusted", BROWSER, "Int(exactly: d.rounded(.towardZero))", "Int(d)", "random"),
    ("Chrome's usage goes down", BROWSER, "b.youtubeUsedMs = max(b.youtubeUsedMs, ytMs)", "b.youtubeUsedMs = ytMs", "random"),
]

def attempt(m):
    name, file, old, new, alone = m
    with tempfile.TemporaryDirectory(prefix="momban-mutant-") as tmp:
        t = pathlib.Path(tmp)
        for d in ("Sources/Core", "Tests"): shutil.copytree(ROOT / d, t / d)
        text = (t / file).read_text()
        if text.count(old) != 1: return name, "STALE", f"OLD occurs {text.count(old)} times in {file}"
        (t / file).write_text(text.replace(old, new))
        files = [str(p) for d in ("Sources/Core", "Tests") for p in sorted((t / d).glob("*.swift"))]
        b = subprocess.run(["swiftc", "-swift-version", "5", "-O", *files, "-o", str(t / "run")], capture_output=True, text=True)
        if b.returncode: return name, "STALE", b.stderr[-400:]
        try: r = subprocess.run([str(t / "run"), *(["--only", alone] if alone else [])], capture_output=True, text=True, timeout=300)
        except subprocess.TimeoutExpired: return name, "caught", "it hung"
        fails = re.findall(r"^FAIL (?:line \d+: )?(.*)", r.stdout, re.M)
        return name, "caught" if r.returncode else "MISSED", f"{len(fails)}×, first: {fails[0][:110]}" if fails else ""

todo = [m for m in MUTANTS if len(sys.argv) < 2 or sys.argv[1] in m[0]]
bad = 0
with concurrent.futures.ThreadPoolExecutor(3) as pool:
    for name, result, detail in pool.map(attempt, todo):
        bad += result != "caught"; print(f"{result:7} {name:42} {detail}", flush=True)
print(f"{len(todo) - bad} of {len(todo)} caught"); sys.exit(bool(bad))
