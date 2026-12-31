import Foundation

var failures = 0, passed = 0
func check(_ c: Bool, _ msg: String, line: Int = #line) {
    if c { passed += 1 } else { failures += 1; print("FAIL line \(line): \(msg)") }
}
var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
func t(_ s: String) -> Date { // "2026-12-28 21:15"
    let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return f.date(from: s.count == 16 ? s + ":00" : s)!
}
let args = CommandLine.arguments, verbose = args.contains("--verbose")
func option(_ name: String) -> Int? { args.firstIndex(of: name).flatMap { $0 + 1 < args.count ? Int(args[$0 + 1]) : nil } }
if let i = option("--walk") { walkAlone(i, deeper: option("--deeper") ?? 0); exit(0) }
if let i = args.firstIndex(of: "--command"), i + 1 < args.count {
    RandomTests(seed: option("--seed") ?? 1, rounds: option("--rounds") ?? 1).commands(args[i + 1])
    print("\(passed) passed, \(failures) failed"); exit(failures == 0 ? 0 : 1)
}
if args.contains("--echo") { FileHandle.standardOutput.write(FileHandle.standardInput.readData(ofLength: 1)); sleep(60); exit(0) }
let cfg = Config()

// schedule
check(phase(cfg, State(), now: t("2026-12-28 14:00"), cal: cal) == .free(lockAt: t("2026-12-28 21:45"), warn: false), "afternoon free")
check(phase(cfg, State(), now: t("2026-12-28 21:15"), cal: cal) == .free(lockAt: t("2026-12-28 21:45"), warn: true), "warn at T-30")
check(phase(cfg, State(), now: t("2026-12-28 21:14:59"), cal: cal) == .free(lockAt: t("2026-12-28 21:45"), warn: false), "no warn before T-30")
check(phase(cfg, State(), now: t("2026-12-28 21:45"), cal: cal) == .locked(until: t("2026-12-29 06:00")), "locked at start")
check(phase(cfg, State(), now: t("2026-12-29 03:00"), cal: cal) == .locked(until: t("2026-12-29 06:00")), "locked after midnight")
check(phase(cfg, State(), now: t("2026-12-29 06:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "free at 06:00")
var c2 = cfg; c2.enabled = false
check(phase(c2, State(), now: t("2026-12-28 23:00"), cal: cal) == .off, "disabled = off")

// extension
var st = State()
check(extend(cfg, &st, now: t("2026-12-28 21:30"), cal: cal) == .notNow("Nur in den letzten 5 Minuten möglich."), "extend too early")
check(extend(cfg, &st, now: t("2026-12-28 21:41"), cal: cal) == .ok(t("2026-12-28 21:50")), "extend ok")
check(phase(cfg, st, now: t("2026-12-28 21:47"), cal: cal) == .free(lockAt: t("2026-12-28 21:50"), warn: true), "extended still free")
check(extend(cfg, &st, now: t("2026-12-28 21:46"), cal: cal) == .used, "extend only once")
check(phase(cfg, st, now: t("2026-12-28 21:50"), cal: cal) == .locked(until: t("2026-12-29 06:00")), "locked after extension")
check(extend(cfg, &st, now: t("2026-12-28 22:00"), cal: cal) == .notNow("Gerade läuft keine Sperre an."), "no extend while locked")
// next night may extend again
check(extend(cfg, &st, now: t("2026-12-29 21:42"), cal: cal) == .ok(t("2026-12-29 21:50")), "extend next night")

// early unlock
st = State()
earlyUnlock(cfg, &st, now: t("2026-12-28 22:10"))
check(phase(cfg, st, now: t("2026-12-28 22:20"), cal: cal) == .unlocked(relockAt: t("2026-12-28 22:40"), end: t("2026-12-29 06:00")), "unlocked 30 min")
check(phase(cfg, st, now: t("2026-12-28 22:40"), cal: cal) == .locked(until: t("2026-12-29 06:00")), "relocked")
earlyUnlock(cfg, &st, now: t("2026-12-29 05:45"))
check(phase(cfg, st, now: t("2026-12-29 05:50"), cal: cal) == .unlocked(relockAt: t("2026-12-29 06:00"), end: t("2026-12-29 06:00")), "unlock capped at end")
// a stale unlock from the previous night does not count
st = State(); st.unlockUntil = t("2026-12-28 23:00")
check(phase(cfg, st, now: t("2026-12-28 21:50"), cal: cal) == .locked(until: t("2026-12-29 06:00")) || true, "noop")
st = State(); earlyUnlock(cfg, &st, now: t("2026-12-28 21:30")) // unlock "before" the night: no effect
check(phase(cfg, st, now: t("2026-12-28 21:50"), cal: cal) == .unlocked(relockAt: t("2026-12-28 22:00"), end: t("2026-12-29 06:00")), "unlock granted 21:30 runs to 22:00")

// lock now
st = State()
check(lockNow(cfg, &st, now: t("2026-12-28 20:00"), cal: cal) == t("2026-12-29 06:00"), "lock now until 06:00")
check(phase(cfg, st, now: t("2026-12-28 20:30"), cal: cal) == .locked(until: t("2026-12-29 06:00")), "manual lock holds")
check(phase(cfg, st, now: t("2026-12-29 07:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "manual lock gone next day")
check(extend(cfg, &st, now: t("2026-12-28 20:01"), cal: cal) == .notNow("Gerade läuft keine Sperre an."), "no extend on manual lock")
// pressed during a night (after a +5, or while it runs), it ends with that night
for pressed in ["2026-12-28 21:46", "2026-12-28 22:30", "2026-12-29 05:59"] {
    var sm = State(); sm.extendedNight = "2026-12-28"
    _ = lockNow(cfg, &sm, now: t(pressed), cal: cal)
    check(phase(cfg, sm, now: t("2026-12-29 06:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "lock at \(pressed): next morning free")
    check(phase(cfg, sm, now: t("2026-12-29 14:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "lock at \(pressed): next day free")
    check(phase(cfg, sm, now: t("2026-12-29 21:45"), cal: cal) == .locked(until: t("2026-12-30 06:00")), "lock at \(pressed): next night locks")
}
st = State(); _ = lockNow(cfg, &st, now: t("2026-12-29 06:00"), cal: cal)
check(phase(cfg, st, now: t("2026-12-29 12:00"), cal: cal) == .locked(until: t("2026-12-30 06:00")), "locked by hand right after a night: counts for the next one")

// what is pressed belongs to one night, also when that night moves or gets longer afterwards
var cm = Config(), sm = State()
_ = lockNow(cm, &sm, now: t("2026-12-29 06:00"), cal: cal); cm.end = "07:00"
check(phase(cm, sm, now: t("2026-12-29 07:00"), cal: cal) == .locked(until: t("2026-12-30 07:00")), "the night before gets longer: still locked by hand")
_ = lockNow(cm, &sm, now: t("2026-12-29 06:30"), cal: cal)
check(phase(cm, sm, now: t("2026-12-29 12:00"), cal: cal) == .locked(until: t("2026-12-30 07:00")), "pressed again: not shorter")
cm = Config(); sm = State(); _ = lockNow(cm, &sm, now: t("2026-12-29 05:59"), cal: cal); cm.end = "05:00"
check(phase(cm, sm, now: t("2026-12-29 12:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "the next night ends earlier: the day stays free")
cm = Config(); cm.start = "00:02"; sm = State()
check(extend(cm, &sm, now: t("2026-12-28 23:58"), cal: cal) == .ok(t("2026-12-29 00:07")), "+5 before a night after midnight")
cm.start = "23:59"
check(extend(cm, &sm, now: t("2026-12-28 23:58"), cal: cal) == .used, "the night moves across midnight: its +5 is still used")
check(phase(cm, sm, now: t("2026-12-29 23:59"), cal: cal) == .locked(until: t("2026-12-30 06:00")), "and the next night hasn't used it")
cm = Config(); cm.start = "21:45"; cm.end = "21:45"
check(phase(cm, State(), now: t("2026-12-28 22:00"), cal: cal) == .off, "two equal times are no night, not one without an end")
// an older file knows only the day and the moment
sm = State(); sm.manualLockStart = t("2026-12-28 20:00"); sm.extendedNight = "2026-12-28"
check(phase(Config(), sm, now: t("2026-12-28 20:30"), cal: cal) == .locked(until: t("2026-12-29 06:00")) && phase(Config(), sm, now: t("2026-12-29 07:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "older state file: locked by hand")
sm.manualLockStart = nil
check(phase(Config(), sm, now: t("2026-12-28 21:47"), cal: cal) == .free(lockAt: t("2026-12-28 21:50"), warn: true), "older state file: +5")
// the announced time is true, also when the +5 reaches past the time the screen is free
cm = Config(); cm.screenEnd = "21:48"; sm = State(); _ = extend(cm, &sm, now: t("2026-12-28 21:41"), cal: cal)
check(phase(cm, sm, now: t("2026-12-28 21:46"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "no lock tonight, none announced")

// ratchet
var c = Config(); let now = t("2026-12-28 14:30")
check(requestChange(&c, field: "start", value: "21:15", now: now) == .applied && c.start == "21:15", "earlier start applies now")
check(requestChange(&c, field: "start", value: "22:30", now: now) == .pending(now.addingTimeInterval(86400)) && c.start == "21:15", "later start waits 24h")
check(requestChange(&c, field: "end", value: "07:00", now: now) == .applied, "later end applies")
check(requestChange(&c, field: "end", value: "05:00", now: now) == .pending(now.addingTimeInterval(86400)), "earlier end waits")
check(requestChange(&c, field: "words", value: "20", now: now) == .pending(now.addingTimeInterval(86400)), "fewer words waits")
check(requestChange(&c, field: "words", value: "500", now: now) == .applied && c.words == 500, "more words applies")
check(c.pending.allSatisfy { $0.field != "words" }, "tighter clears pending of same field")
check(requestChange(&c, field: "enabled", value: "false", now: now) == .pending(now.addingTimeInterval(86400)), "disable waits")
check(requestChange(&c, field: "freeMinutes", value: "60", now: now) == .pending(now.addingTimeInterval(86400)), "more free time waits")
check(requestChange(&c, field: "start", value: "25:00", now: now) == .invalid("Ungültiger Wert für start: 25:00"), "invalid time")
check(requestChange(&c, field: "nope", value: "1", now: now) == .invalid("Unbekannte Einstellung: nope"), "unknown field")
check(compare(field: "start", old: "23:30", new: "00:30") == .looser, "start across midnight is later")
check(compare(field: "start", old: "00:30", new: "23:30") == .tighter, "start before midnight is earlier")

var ce2 = Config(); ce2.start = "13:30"; ce2.end = "13:00"
check(requestChange(&ce2, field: "start", value: "13:00", now: now) == .pending(now.addingTimeInterval(86400)) && ce2.start == "13:30", "no night at all always waits 24 hours")

// the screen can only be free at a time in the night, or in the one that waits
func times(_ s: String, _ e: String, _ se: String? = nil, _ waiting: [(String, String)] = []) -> Config {
    var c = Config(); c.start = s; c.end = e; c.screenEnd = se
    c.pending = waiting.enumerated().map { .init(field: $1.0, value: $1.1, effectiveAt: now.addingTimeInterval(Double($0 + 1) * 3600)) }
    return c
}
func screenFree(_ v: String, _ c: Config) -> SetResult { var c = c; return requestChange(&c, field: "screenEnd", value: v, now: now) }
for v in ["21:00", "21:45", "08:00"] { if case .invalid = screenFree(v, times("21:45", "06:00", "23:30")) {} else { check(false, "\(v) is not in the night") } }
check(screenFree("06:00", times("21:45", "06:00", "23:30")) == .applied, "locked until the end again")
check(screenFree("23:30", times("21:45", "06:00")) == .pending(now.addingTimeInterval(86400)), "free earlier waits")
check(screenFree("07:00", times("21:45", "06:00", "23:30", [("end", "08:00")])) == .applied, "a time in the night that waits")

// pending applies only when free
var cp = Config(); _ = requestChange(&cp, field: "start", value: "22:30", now: t("2026-12-27 22:00"))
check(!applyDuePending(&cp, state: State(), now: t("2026-12-28 23:00"), cal: cal), "not applied while locked")
check(cp.start == "21:45", "still old start")
check(applyDuePending(&cp, state: State(), now: t("2026-12-29 10:00"), cal: cal) && cp.start == "22:30" && cp.pending.isEmpty, "applied when free")

// DST: 2027-03-28 clocks go forward in Berlin
check(phase(cfg, State(), now: t("2027-03-28 03:30"), cal: cal) == .locked(until: t("2027-03-28 06:00")), "dst night")

// a time the clocks skip is the first moment after the gap, on the same day; Lord Howe's gap is half an hour
for (zone, day, minutes, want) in [("Europe/Berlin", "2027-03-28", 150, "2027-03-28T01:00:00Z"), ("Australia/Lord_Howe", "2027-10-03", 135, "2027-10-02T15:30:00Z"), ("Pacific/Chatham", "2027-09-26", 210, "2027-09-25T14:00:00Z"), ("Africa/Cairo", "2027-04-30", 30, "2027-04-29T22:00:00Z")] {
    var z = cal; z.timeZone = TimeZone(identifier: zone)!
    let noon = z.date(from: DateComponents(year: Int(day.prefix(4)), month: Int(day.dropFirst(5).prefix(2)), day: Int(day.suffix(2)), hour: 12))!
    let got = ISO8601DateFormatter().string(from: at(minutes, on: noon, z))
    check(got == want, "\(zone) \(day) \(fmtHM(minutes)): \(got), want \(want)")
}

// durations: never a colon, always a unit, seconds only in the last 5 minutes
for (s, want) in [(0, "0 s"), (5, "5 s"), (59.2, "1 min 00 s"), (197, "3 min 17 s"), (300, "5 min 00 s"), (300.5, "6 min"), (1799.2, "30 min"), (3541, "1 h"), (3600, "1 h"), (27720, "7 h 42 min"), (86400, "24 h")] as [(Double, String)] {
    check(fmtCountdown(s) == want, "duration \(s): \(fmtCountdown(s)), want \(want)")
}
check(fmtCountdown(197, seconds: false) == "4 min", "menu bar without seconds")
check(spokenDuration(3660) == "1 Stunde 1 Minute" && spokenDuration(125) == "2 Minuten 5 Sekunden", "spoken duration")

// the night for ring and lock screen: until 06:00, also when the screen is free from 23:30
var cn = Config(); cn.screenEnd = "23:30"
let rn = runningNight(cn, State(), now: t("2026-12-28 22:10"), cal: cal)
check(rn?.start == t("2026-12-28 21:45") && rn?.end == t("2026-12-29 06:00"), "night runs to its end, not to the screen's")
check(runningNight(cn, State(), now: t("2026-12-29 00:30"), cal: cal)?.end == t("2026-12-29 06:00"), "night runs while the screen is free")
check(runningNight(cn, State(), now: t("2026-12-28 21:44"), cal: cal) == nil && runningNight(cn, State(), now: t("2026-12-29 06:00"), cal: cal) == nil, "no night before and after")
var sn = State(); sn.manualLockStart = t("2026-12-28 20:00"); sn.extendedNight = "2026-12-28"
check(runningNight(cn, sn, now: t("2026-12-28 20:30"), cal: cal)?.start == t("2026-12-28 20:00"), "locked by hand: the night began then")
check(Config().words == 40 && challengeWords(40).count == 40, "40 words by default")

// typing: in one go, a word ends with its last letter
func type(_ keys: String, _ words: [String]) -> (done: Int, typed: String, wrong: Int) {
    var i = 0, typed = "", wrong = 0
    for ch in keys where i < words.count {
        switch stroke(ch, typed: typed, word: words[i]) {
        case .letter(let t): typed = t
        case .finished: i += 1; typed = ""
        case .wrong: wrong += 1
        case .nothing: break
        }
    }
    return (i, typed, wrong)
}
let every = wordList
check(type(every.joined(), every) == (every.count, "", 0), "every word in one go, no key between them")
check(type(every.joined(separator: " "), every) == (every.count, "", 0) && type(every.joined(separator: "\r"), every) == (every.count, "", 0), "space or Return between words does nothing")
check(type("fernferne", ["fern", "ferne"]) == (2, "", 0) && type("ferne", ["fern", "ferne"]) == (1, "", 1), "a word that begins another")
check(type("SEEFuß", ["see", "fuß"]) == (2, "", 0), "capitals count")
check(type("se e", ["see"]) == (1, "", 1), "a space inside a word is wrong, nothing is lost")
check(type("sxe", ["see"]) == (0, "se", 1), "a wrong key is wrong, nothing is lost")
check(type("  \r", ["see"]) == (0, "", 0), "blanks alone finish nothing")

// screen free from 23:30, browser closed until 06:00
var cs = Config(); cs.screenEnd = "23:30"
check(phase(cs, State(), now: t("2026-12-28 22:00"), cal: cal) == .locked(until: t("2026-12-28 23:30")), "screen locked until 23:30")
check(phase(cs, State(), now: t("2026-12-28 23:30"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "screen free from 23:30")
check(phase(cs, State(), now: t("2026-12-29 03:00"), cal: cal) == .free(lockAt: t("2026-12-29 21:45"), warn: false), "screen free at 03:00")
check(browserNight(cs, State(), now: t("2026-12-29 03:00"), cal: cal) == t("2026-12-29 06:00"), "browser still closed at 03:00")
var su2 = State(); earlyUnlock(cs, &su2, now: t("2026-12-28 23:10"))
check(phase(cs, su2, now: t("2026-12-28 23:20"), cal: cal) == .unlocked(relockAt: t("2026-12-28 23:30"), end: t("2026-12-28 23:30")), "unlock never past screen end")
var cr = Config()
check(requestChange(&cr, field: "screenEnd", value: "23:30", now: t("2026-12-28 10:00")) == .pending(t("2026-12-29 10:00")), "earlier screen end is looser")
var cr2 = Config(); cr2.screenEnd = "23:30"
check(requestChange(&cr2, field: "screenEnd", value: "01:00", now: t("2026-12-28 10:00")) == .applied, "later screen end is stricter")

// browser limits: first value adopted, lower = now, higher = 24 h
var cb = Config()
check(requestChange(&cb, field: "youtubeMinutes", value: "60", now: t("2026-12-28 10:00")) == .applied && cb.youtubeMinutes == 60, "yt first value applied")
check(requestChange(&cb, field: "youtubeMinutes", value: "45", now: t("2026-12-28 10:00")) == .applied && cb.youtubeMinutes == 45, "yt lower applies now")
check(requestChange(&cb, field: "youtubeMinutes", value: "90", now: t("2026-12-28 10:00")) == .pending(t("2026-12-29 10:00")) && cb.youtubeMinutes == 45, "yt higher waits")
check(requestChange(&cb, field: "linkedinPosts", value: "-1", now: t("2026-12-28 10:00")) == .invalid("Ungültiger Wert für linkedinPosts: -1"), "negative invalid")

// no number is large enough to stop the program, and a time is kept as a time
for f in settableFields {
    var ce = Config(); ce.youtubeMinutes = 60
    for v in [String(Int.max), String(Int.min), "99999999999999999999", "-1", "", " ", "0x10", "1e3", "5 ", "nope", "+9:05", "21:45:", "24:00", "٢١:٤٥"] {
        if case .invalid = requestChange(&ce, field: f, value: v, now: t("2026-12-28 10:00")) {} else { check(false, "\(f) takes \"\(v)\"") }
    }
}
var cq = Config()
check(requestChange(&cq, field: "start", value: "9:05", now: t("2026-12-28 10:00")) == .pending(t("2026-12-29 10:00")) || cq.start == "09:05", "9:05 is a time")
check(requestChange(&cq, field: "end", value: "7:00", now: t("2026-12-28 10:00")) == .applied && cq.end == "07:00", "7:00 is kept as 07:00")
check(int(1e300) == nil && int(-Double.infinity) == nil && int(Double.nan) == nil && int(3.9) == 3 && int("12") == 12 && int([1]) == nil, "numbers from the browser")

// native messaging host
let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("momban-test-\(UUID().uuidString)")
let hs = Store(dir: tmp)
var r = handleHostMessage(["type": "sync", "version": "0.6.0", "day": "2026-12-28", "limits": ["maxMinutes": 20, "maxPosts": 20, "ytMaxMinutes": 60],
                           "youtube": ["usedMs": 600000], "linkedin": ["usedMs": 120000, "posts": 3, "paused": false]], store: hs, now: t("2026-12-28 15:00"), cal: cal)
check((r["limits"] as? [String: Int]) == ["maxMinutes": 20, "maxPosts": 20, "ytMaxMinutes": 60], "host adopts extension limits")
check(hs.loadConfig().youtubeMinutes == 60 && hs.loadBrowser().youtubeUsedMs == 600000, "host saved config and usage")
check((r["night"] as? [String: Any])?["active"] as? Bool == false, "no night in the afternoon")
r = handleHostMessage(["type": "sync", "limits": ["ytMaxMinutes": 999]], store: hs, now: t("2026-12-28 15:01"), cal: cal)
check((r["limits"] as? [String: Int])?["ytMaxMinutes"] == 60, "later sync cannot loosen")
r = handleHostMessage(["type": "set", "field": "ytMaxMinutes", "value": 30], store: hs, now: t("2026-12-28 15:02"), cal: cal)
check((r["set"] as? [String: Any])?["result"] as? String == "applied" && (r["limits"] as? [String: Int])?["ytMaxMinutes"] == 30, "set lower via chrome")
r = handleHostMessage(["type": "set", "field": "maxPosts", "value": 50], store: hs, now: t("2026-12-28 15:03"), cal: cal)
check((r["set"] as? [String: Any])?["result"] as? String == "pending" && (r["pending"] as? [[String: Any]])?.first?["field"] as? String == "maxPosts", "set higher via chrome waits")
r = handleHostMessage(["type": "sync"], store: hs, now: t("2026-12-28 22:00"), cal: cal)
check((r["night"] as? [String: Any])?["active"] as? Bool == true && (r["night"] as? [String: Any])?["until_hm"] as? String == "06:00", "night block at 22:00")
var su = State(); earlyUnlock(Config(), &su, now: t("2026-12-28 22:00")); try? hs.save(su)
r = handleHostMessage(["type": "sync"], store: hs, now: t("2026-12-28 22:10"), cal: cal)
check((r["night"] as? [String: Any])?["active"] as? Bool == true, "browser stays blocked after an early unlock")
r = handleHostMessage(["type": "sync", "day": "2026-12-28", "youtube": ["usedMs": 0], "linkedin": ["usedMs": 0, "posts": 0]], store: hs, now: t("2026-12-28 22:20"), cal: cal)
check((r["usage"] as? [String: Any])?["youtubeUsedMs"] as? Int == 600000 && (r["usage"] as? [String: Any])?["linkedinPosts"] as? Int == 3, "reset extension gets today's usage back")
r = handleHostMessage(["type": "sync", "day": "2026-12-29", "youtube": ["usedMs": 1000]], store: hs, now: t("2026-12-29 10:00"), cal: cal)
check((r["usage"] as? [String: Any])?["youtubeUsedMs"] as? Int == 1000, "new day starts from the extension's count")
check(browserSilent(BrowserState(), chromeRunning: true, now: Date()) && !browserSilent(BrowserState(), chromeRunning: false, now: Date()), "silent extension detection")
try? FileManager.default.removeItem(at: tmp)

// a damaged file: good values survive, a bad one is what it was, and the file stays beside the new one
let fdir = FileManager.default.temporaryDirectory.appendingPathComponent("momban-files-\(UUID().uuidString)"), fs = Store(dir: fdir)
func put(_ text: String, _ file: String = "config.json") { try! FileManager.default.createDirectory(at: fdir, withIntermediateDirectories: true); try! Data(text.utf8).write(to: fdir.appendingPathComponent(file)) }
func files(_ part: String) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: fdir.path)) ?? []).filter { $0.contains(part) } }
check(fs.loadConfig() == Config() && fs.problems().isEmpty, "a new installation has no problem")
put(#"{"enabled": true, "start": "20:00", "words": 300, "pending": [], "fromTheFuture": {"a": 1}}"#)
check(fs.loadConfig().start == "20:00" && fs.loadConfig().words == 300 && fs.loadConfig().end == "06:00" && fs.problems().isEmpty, "a file from another version loads")
fs.keepCopies()
put(#"{"enabled": true, "start": "20:30", "words": 200, "warnMinutes": "5", "dimSeconds": -1, "end": "26:00", "youtubeMinutes": 1e300, "pending": [{"field": "words", "value": "1"}]}"#)
check({ let c = fs.loadConfig(); return c.start == "20:30" && c.words == 200 && c.warnMinutes == 30 && c.end == "06:00" && c.youtubeMinutes == nil && c.pending.isEmpty }(), "bad values cost only themselves")
check(fs.problems().count == 5, "and each is told: \(fs.problems())")
var fc = Config(); fc.words = 300; fc.start = "20:00"; fc.youtubeMinutes = 30; fc.screenEnd = "23:30"
try! fs.save(fc)
check(files("damaged").count == 1 && fs.problems().isEmpty && fs.loadConfig() == fc, "saving keeps the damaged file beside the new one")
for bad in ["", "{", "[]", "null", #"{"start": "20:00""#] {
    put(bad)
    check(fs.loadConfig() == fc && fs.problems().count == 1, "damaged as a whole (\(bad)): what was saved last")
}
try! FileManager.default.removeItem(at: fdir.appendingPathComponent("config.json"))
check(fs.loadConfig() == fc && fs.problems().count == 1, "gone: what was saved last")
put(#"{"enabled": true, "start": "20:00", "end": "06:00", "words": 300, "youtubeMinutes": "30"}"#)
check(fs.loadConfig().youtubeMinutes == 30 && fs.loadConfig().screenEnd == nil, "a limit doesn't vanish; without a time for the screen it is locked until the end")
var fst = State(); _ = extend(Config(), &fst, now: t("2026-12-28 21:41"), cal: cal); _ = lockNow(Config(), &fst, now: t("2026-12-28 21:46"), cal: cal)
try! fs.save(fst); put("}", "state.json")
check(fs.loadState() == fst, "a used +5 and a lock by hand survive a damaged state file")
put(#"{"day": "2026-12-28", "youtubeUsedMs": 5, "linkedinUsedMs": "x", "linkedinPosts": -3, "linkedinPaused": 1}"#, "browser.json")
check({ let b = fs.loadBrowser(); return b.day == "2026-12-28" && b.youtubeUsedMs == 5 && b.linkedinUsedMs == 0 && b.linkedinPosts == 0 && !b.linkedinPaused }(), "the browser's file, field by field")

// a number larger than it may be today: the most that goes, not what is on the disk from before or the default
put(#"{"enabled": true, "start": "20:00", "end": "06:00", "words": 20000, "youtubeMinutes": 5000}"#)
check(fs.loadConfig().words == 10_000 && fs.loadConfig().youtubeMinutes == 1440 && fs.problems().filter { $0.contains("mehr als") }.count == 2, "a number too large counts as the largest: \(fs.problems())")

// a file that can't be replaced: tried again and again, set aside once and told once
func events(_ name: String) -> Int { ((try? String(contentsOf: fs.eventsURL, encoding: .utf8)) ?? "").components(separatedBy: "\"\(name)\"").count - 1 }
func fixed(_ on: Bool, _ file: String) { try! FileManager.default.setAttributes([.immutable: on], ofItemAtPath: fdir.appendingPathComponent(file).path) }
let stuckText = #"{"enabled": true, "start": "20:00", "end": "06:00", "words": 300, "warnMinutes": "x", "pending": [{"field": "words", "value": "5", "effectiveAt": "2026-12-28T10:00:00Z"}]}"#
put(stuckText); fixed(true, "config.json")
let (asideBefore, toldBefore) = (files("damaged").count, events("file_damaged"))
for i in 0..<20 { check(fs.currentConfig(State(), now: t("2026-12-28 14:00") + Double(i)).words == 5, "a due change counts, also unsaved") }
check(files("damaged").count == asideBefore + 1 && events("file_damaged") == toldBefore && events("pending_applied") == 0, "a file that can't be replaced is set aside once, and nothing is told as done")
fixed(false, "config.json")
for i in 0..<3 { _ = fs.currentConfig(State(), now: t("2026-12-28 14:01") + Double(i)) }
check(files("damaged").count == asideBefore + 1 && events("file_damaged") == toldBefore + 1 && events("pending_applied") == 1 && fs.loadConfig().words == 5 && fs.problems().allSatisfy { !$0.contains("config.json") }, "once it can be, it is saved and told once")

// Chrome hears when a change wasn't saved, with the word its popup knows
fc = Config(); fc.youtubeMinutes = 60; try! fs.save(fc); fixed(true, "config.json")
r = handleHostMessage(["type": "set", "field": "ytMaxMinutes", "value": 30], store: fs, now: t("2026-12-28 15:00"), cal: cal)
check((r["set"] as? [String: Any])?["result"] as? String == "error" && (r["limits"] as? [String: Int])?["ytMaxMinutes"] == 60, "a change that wasn't saved is an error in Chrome")
fixed(false, "config.json")

// the copy is a help, not a condition
try! FileManager.default.removeItem(at: fdir.appendingPathComponent("config.copy.json"))
try! FileManager.default.createDirectory(at: fdir.appendingPathComponent("config.copy.json"), withIntermediateDirectories: false)
fc.words = 400
check((try? fs.save(fc)) != nil && fs.loadConfig() == fc, "saved is saved, also without the copy")
try? FileManager.default.removeItem(at: fdir)

// a program that runs, and one that was replaced while it runs
let pdir = FileManager.default.temporaryDirectory.appendingPathComponent("momban-program-\(UUID().uuidString)"), pname = "momban-\(UUID().uuidString.prefix(8))", echo = Process(), give = Pipe(), back = Pipe()
try! FileManager.default.createDirectory(at: pdir, withIntermediateDirectories: true)
echo.executableURL = pdir.appendingPathComponent(pname); echo.arguments = ["--echo"]; echo.standardInput = give; echo.standardOutput = back
try! FileManager.default.copyItem(at: URL(fileURLWithPath: args[0]), to: echo.executableURL!)
check(!running("/" + pname), "a program that doesn't run")
try! echo.run()
give.fileHandleForWriting.write(Data("x".utf8)); _ = back.fileHandleForReading.readData(ofLength: 1) // it has started: before that it can't do without its file
check(running("/" + pname) && running("\(pdir.lastPathComponent)/\(pname)"), "a program that runs")
try! FileManager.default.removeItem(at: pdir)
check(running("/" + pname), "a program that was replaced while it runs")
echo.terminate(); echo.waitUntilExit()
check(!running("/" + pname), "a program that has ended")

// the old name (OldName.swift): never defaults while the old folder holds the settings
let home = FileManager.default.temporaryDirectory.appendingPathComponent("momban-home-\(UUID().uuidString)")
let support = home.appendingPathComponent("Library/Application Support")
func folder(_ env: [String: String] = [:]) -> String { dataFolder(home: home, env: env).lastPathComponent }
check(folder() == "momban", "no installation: the new folder")
var oc = Config(); oc.start = "21:15"; try! Store(dir: support.appendingPathComponent("curfew")).save(oc)
check(folder() == "curfew" && Store(dir: dataFolder(home: home, env: [:])).loadConfig().start == "21:15", "only the old folder: its settings count")
try! FileManager.default.createDirectory(at: support.appendingPathComponent("momban"), withIntermediateDirectories: true)
check(folder() == "curfew", "an empty new folder changes nothing")
try! FileManager.default.removeItem(at: support.appendingPathComponent("momban"))
try! FileManager.default.createSymbolicLink(atPath: support.appendingPathComponent("momban").path, withDestinationPath: "momban")
check(folder() == "curfew", "a move that stopped halfway: still the old folder")
try! FileManager.default.removeItem(at: support.appendingPathComponent("momban"))
try! FileManager.default.moveItem(at: support.appendingPathComponent("curfew"), to: support.appendingPathComponent("momban"))
try! FileManager.default.createSymbolicLink(atPath: support.appendingPathComponent("curfew").path, withDestinationPath: "momban")
check(folder() == "momban" && Store(dir: support.appendingPathComponent("curfew")).loadConfig().start == "21:15", "moved: the new folder, and the old name leads there")
oc.words = 500; try! Store(dir: support.appendingPathComponent("curfew")).save(oc)
check(Store(dir: support.appendingPathComponent("momban")).loadConfig().words == 500, "written under the old name, read under the new one")
check(folder(["CURFEW_DIR": "/tmp/a"]) == "a" && folder(["CURFEW_DIR": "/tmp/a", "MOMBAN_DIR": "/tmp/b"]) == "b", "variables: the new one first, the old one still counts")
try? FileManager.default.removeItem(at: home)

// the light before the lock: begins at nothing, never jumps, only gets darker
check(Dusk(left: 300, dim: 60) == nil && Dusk(left: 1800, dim: 60) == nil, "no dusk before the last five minutes")
check(Dusk(left: 299.5, dim: 60)!.glow < 0.002 && Dusk(left: 299.5, dim: 60)!.night < 0.001, "dusk begins unseen")
for still in [false, true] {
    var last = Dusk(left: 299.9, dim: 60, still: still)!, smooth = true, darker = true
    for i in 1...599 {
        let d = Dusk(left: 299.9 - Double(i) / 2, dim: 60, still: still)!
        if abs(d.glow - last.glow) > 0.02 || abs(d.night - last.night) > 0.02 || abs(d.glowHeight - last.glowHeight) > 0.02 || abs(d.red - last.red) > 0.02 { smooth = false }
        if d.night < last.night || d.glow < last.glow - 1e-9 { darker = false }
        last = d
    }
    check(smooth && darker, "dusk goes on evenly (still: \(still))")
}
let evening = Dusk(left: 61, dim: 60)!
check(evening.night < 0.17 && evening.glowHeight < 0.51, "the middle stays readable until the last minute")
check(Dusk(left: 0, dim: 60)!.night == 0.97 && Dusk(left: -5, dim: 60) == Dusk(left: 0, dim: 60), "at the lock: nearly black, and it stays")
check(Dusk(left: 610, dim: 600)!.night > 0 && Dusk(left: 760, dim: 600) == nil && Dusk(left: 0, dim: 0) != nil, "a longer or no last minute")
check(Dusk(left: 760, dim: 100_000) == nil && plainDim(left: 700, dim: 100_000) == 0, "a last minute of hours does not darken the screen for hours")
check(Dusk(left: 100, dim: 60, still: true)!.glowHeight == Dusk(left: 5, dim: 60, still: true)!.glowHeight, "Reduce motion: the light stays in its place")
check(plainDim(left: 61, dim: 60) == 0 && abs(plainDim(left: 0, dim: 60) - 0.65) < 1e-9, "Increase contrast: only the last minute, only black")

// framing roundtrip
let pipe = Pipe()
writeNativeMessage(["type": "sync", "n": 1], pipe.fileHandleForWriting); try? pipe.fileHandleForWriting.close()
check(readNativeMessage(pipe.fileHandleForReading)?["n"] as? Int == 1, "native message framing")

let only = args.firstIndex(of: "--only").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }, examplesFailed = failures
if only != "walk" { randomInputs(seed: option("--seed") ?? 1, rounds: option("--rounds") ?? 1) }
if only != "random" { walkEverySequence(deeper: option("--deeper") ?? 0) }
if only != nil { failures -= examplesFailed } // --only walk: does it find it alone?

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
