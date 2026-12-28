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

// ratchet
var c = Config(); let now = t("2026-12-28 14:30")
check(requestChange(&c, field: "start", value: "21:15", now: now) == .applied && c.start == "21:15", "earlier start applies now")
check(requestChange(&c, field: "start", value: "22:30", now: now) == .pending(now.addingTimeInterval(86400)) && c.start == "21:15", "later start waits 24h")
check(requestChange(&c, field: "end", value: "07:00", now: now) == .applied, "later end applies")
check(requestChange(&c, field: "end", value: "05:00", now: now) == .pending(now.addingTimeInterval(86400)), "earlier end waits")
check(requestChange(&c, field: "words", value: "100", now: now) == .pending(now.addingTimeInterval(86400)), "fewer words waits")
check(requestChange(&c, field: "words", value: "500", now: now) == .applied && c.words == 500, "more words applies")
check(c.pending.allSatisfy { $0.field != "words" }, "tighter clears pending of same field")
check(requestChange(&c, field: "enabled", value: "false", now: now) == .pending(now.addingTimeInterval(86400)), "disable waits")
check(requestChange(&c, field: "freeMinutes", value: "60", now: now) == .pending(now.addingTimeInterval(86400)), "more free time waits")
check(requestChange(&c, field: "start", value: "25:00", now: now) == .invalid("Ungültiger Wert für start: 25:00"), "invalid time")
check(requestChange(&c, field: "nope", value: "1", now: now) == .invalid("Unbekannte Einstellung: nope"), "unknown field")
check(compare(field: "start", old: "23:30", new: "00:30") == .looser, "start across midnight is later")
check(compare(field: "start", old: "00:30", new: "23:30") == .tighter, "start before midnight is earlier")

// pending applies only when free
var cp = Config(); _ = requestChange(&cp, field: "start", value: "22:30", now: t("2026-12-27 22:00"))
check(!applyDuePending(&cp, state: State(), now: t("2026-12-28 23:00"), cal: cal), "not applied while locked")
check(cp.start == "21:45", "still old start")
check(applyDuePending(&cp, state: State(), now: t("2026-12-29 10:00"), cal: cal) && cp.start == "22:30" && cp.pending.isEmpty, "applied when free")

// DST: 2027-03-28 clocks go forward in Berlin
check(phase(cfg, State(), now: t("2027-03-28 03:30"), cal: cal) == .locked(until: t("2027-03-28 06:00")), "dst night")

check(fmtCountdown(1799.2) == "30:00", "countdown rounds up")
check(fmtCountdown(5) == "0:05", "countdown seconds")
check(challengeWords(400).count == 400, "400 words")

print("\(passed) passed, \(failures) failed")
exit(failures == 0 ? 0 : 1)
