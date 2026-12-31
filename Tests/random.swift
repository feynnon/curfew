import Foundation

// Random inputs and rules that hold for every one of them. The seed is fixed, so a build tests the same every time and
// a failure can be repeated: build/momban-tests --seed 7 --rounds 20 takes other inputs, and twenty times as many.

/// SplitMix64: small, and the same numbers on every Mac.
struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func int(_ r: ClosedRange<Int>) -> Int { Int.random(in: r, using: &self) }
    mutating func pick<T>(_ a: [T]) -> T { a[int(0...(a.count - 1))] }
    mutating func chance(_ percent: Int) -> Bool { int(1...100) <= percent }
}

/// What is being tried, for the case that it stops the program.
private var trying = strdup("")
private func attempt(_ what: String) { free(trying); trying = strdup(what) }

final class RandomTests {
    var dice: Dice
    let seed: Int, rounds: Int
    init(seed: Int, rounds: Int) { dice = Dice(state: UInt64(bitPattern: Int64(seed))); self.seed = seed; self.rounds = rounds }
    let zones = ["Europe/Berlin", "America/New_York", "Australia/Lord_Howe", "Asia/Kolkata", "Africa/Cairo", "America/Santiago", "Pacific/Chatham", "Pacific/Kiritimati", "UTC"]
    var told: Set<String> = []

    func rule(_ ok: Bool, _ name: String, _ input: @autoclosure () -> String) {
        if ok || told.contains(name) { return }
        told.insert(name); check(false, "\(name)\n      with \(input())\n      again: build/momban-tests --seed \(seed) --rounds \(rounds)")
    }

    func hm() -> String { fmtHM(dice.pick([0, 1, 119, 120, 121, 150, 179, 180, 360, 719, 720, 1305, 1439, dice.int(0...1439)])) }
    func config() -> Config {
        var c = Config(); c.start = hm(); c.end = hm()
        if dice.chance(40) { c.screenEnd = hm() }
        c.extendMinutes = dice.pick([0, 5, 60, 1440]); c.warnMinutes = dice.pick([0, 30, 1440]); c.extendWindowMinutes = dice.pick([0, 5, 1440]); c.freeMinutes = dice.pick([0, 30, 1440])
        return c
    }
    /// Half of the moments lie around a clock change.
    func moment(_ zone: TimeZone) -> Date {
        let day = Date(timeIntervalSince1970: 1_798_700_000 + Double(dice.int(0...730)) * 86400 + Double(dice.int(0...86399)))
        guard dice.chance(50), let change = zone.nextDaylightSavingTimeTransition(after: day) else { return day }
        return change.addingTimeInterval(Double(dice.int(-1600...1600)) * 60)
    }

    // MARK: Times

    func times() {
        for _ in 0..<(3000 * rounds) {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: dice.pick(zones))!
            let c = config(), now = moment(cal.timeZone)
            var s = State()
            if dice.chance(20) { _ = extend(c, &s, now: now.addingTimeInterval(Double(dice.int(-600...0)) * 60), cal: cal) }
            if dice.chance(20) { _ = lockNow(c, &s, now: now.addingTimeInterval(Double(dice.int(-600...0)) * 60), cal: cal) }
            if dice.chance(20) { earlyUnlock(c, &s, now: now.addingTimeInterval(Double(dice.int(-60...0)) * 60)) }
            func what() -> String { "\(c.start)-\(c.end), screen \(c.screenEnd ?? "-"), +\(c.extendMinutes), \(s), \(ISO8601DateFormatter().string(from: now)) in \(cal.timeZone.identifier)" }
            attempt("a time: \(c) \(s) \(now) \(cal.timeZone.identifier)")

            if let n = currentOrNextNight(c, now: now, cal: cal) {
                let day = (parseHM(c.end)! - parseHM(c.start)! + 1440) % 1440, length = n.end.timeIntervalSince(n.start) / 60
                // A clock change makes a night an hour longer or shorter, never more. One inside the gap has no length.
                rule(length >= 0 && abs(length - Double(day)) <= 60, "a night has the length its times say", what() + ": \(length) min")
                rule(n.end > now && n.start.timeIntervalSince(now) <= 25 * 3600 + 3600, "the night is the running or the next one", what())
                for (moment, text) in [(n.start, c.start), (n.end, c.end)] {
                    let clock = cal.dateComponents([.hour, .minute], from: moment), late = clock.hour! * 60 + clock.minute! - parseHM(text)!
                    let gap = cal.timeZone.nextDaylightSavingTimeTransition(after: moment.addingTimeInterval(-1)) == moment
                    rule(late == 0 || (gap && (1...60).contains(late)), "it begins and ends when the clock says so, or right after the gap", what())
                }
            } else { rule(c.start == c.end, "only two equal times are no night", what()) }

            // The phase follows its own announcements: nothing changes before the moment it names.
            var x = now
            for _ in 0..<6 {
                let p = phase(c, s, now: x, cal: cal)
                let next: Date
                switch p {
                case .off: next = .distantFuture
                case .free(let at, _): next = at
                case .unlocked(let relock, _): next = relock
                case .locked(let until): next = until
                }
                if p == .off { break }
                rule(next > x, "what comes next lies ahead", what() + ": \(p) at \(x)")
                if next <= x { break }
                let between = x.addingTimeInterval(next.timeIntervalSince(x) * Double(dice.int(1...99)) / 100)
                for y in [between, next.addingTimeInterval(-0.5)] where y >= x {
                    let q = phase(c, s, now: y, cal: cal)
                    switch (p, q) {
                    case (.free(let a, let warned), .free(let b, let warn)): rule(a == b && (warn || !warned), "the phase never jumps", what() + ": \(p), then \(q)")
                    default: rule(p == q, "the phase never jumps", what() + ": \(p), then \(q)")
                    }
                }
                x = next
            }
        }
    }

    // MARK: Stricter or looser

    /// What a day's 1,440 minutes look like: closed or open. Slow and plain, to compare with the real function.
    func day(_ c: Config) -> (night: [Bool], screen: [Bool]) {
        var night = [Bool](repeating: false, count: 1440), screen = night
        let end = parseHM(c.end)!, free = c.screenEnd.flatMap(parseHM)
        var m = parseHM(c.start)!, on = true
        while m != end { night[m] = true; if m == free, m != parseHM(c.start)! { on = false }; screen[m] = on; m = (m + 1) % 1440 }
        return (night, screen)
    }
    func settings() {
        // A new setting needs its direction here too. If this fails: decide whether more of it is stricter.
        let more: [String: Bool] = ["words": true, "warnMinutes": true, "dimSeconds": true, "freeMinutes": false, "extendMinutes": false, "extendWindowMinutes": false, "youtubeMinutes": false, "linkedinMinutes": false, "linkedinPosts": false]
        let now = Date(timeIntervalSince1970: 1_798_700_000), later = SetResult.pending(now.addingTimeInterval(86400))
        for f in settableFields where !["start", "end", "screenEnd", "enabled"].contains(f) {
            guard let up = more[f] else { check(false, "the setting \(f) has no direction: is more of it stricter or looser?"); continue }
            for _ in 0..<(100 * rounds) {
                let a = dice.int(1...1440), b = dice.int(1...1440)
                var c = Config(); c.setRaw(f, String(a)); let was = c
                let r = requestChange(&c, field: f, value: String(b), now: now)
                if a == b { rule(r == .unchanged && c == was, "the same value changes nothing", "\(f) \(a)") }
                else if (b > a) == up { rule(r == .applied && c.get(f) == String(b) && c.pending.isEmpty, "stricter applies at once", "\(f) \(a) → \(b)") }
                else { rule(r == later && c.get(f) == String(a) && c.pending.count == 1, "looser waits 24 hours", "\(f) \(a) → \(b)") }
            }
        }
        for (a, b, want) in [("true", "false", later), ("false", "true", .applied)] { var c = Config(); c.setRaw("enabled", a); check(requestChange(&c, field: "enabled", value: b, now: now) == want, "enabled \(a) → \(b)") }
        var compared = 0
        for _ in 0..<(4000 * rounds) {
            var c = config(); if dice.chance(60) { c.start = fmtHM(dice.int(1140...1439)); c.end = fmtHM(dice.int(240...600)) }
            let f = dice.pick(["start", "end", "screenEnd"]), v = hm(), was = c
            if c.get(f) == v { continue }
            let r = requestChange(&c, field: f, value: v, now: now)
            var new = was; new.setRaw(f, v)
            if was.hasNight, !new.hasNight { rule(r == later, "no night at all always waits 24 hours", "\(was.start)-\(was.end): \(f) \(v) gives \(r)"); continue }
            let (o, n) = (day(was), day(new)), closed = (0..<1440).allSatisfy { (!o.night[$0] || n.night[$0]) && (!o.screen[$0] || n.screen[$0]) }
            if case .invalid = r { rule(f == "screenEnd" && c == was, "only a time outside the night is refused", "\(was.start)-\(was.end), \(f) \(v)"); continue }
            // Free in the night, or the moment it ends: the minute before is a minute of the night.
            if f == "screenEnd", was.hasNight { rule(o.night[(parseHM(v)! + 1439) % 1440], "the screen gets free only in the night", "\(was.start)-\(was.end): \(v) gives \(r)") }
            guard ordinary(was), ordinary(new) else { continue }
            compared += 1
            rule(r == (closed ? .applied : later), "a night is stricter if it closes at least the same minutes", "\(was.start)-\(was.end), screen \(was.screenEnd ?? "-"): \(f) \(v) gives \(r)")
        }
        rule(compared > 500 * rounds, "enough ordinary nights were compared", "\(compared)")
    }

    // MARK: Files

    func junk() -> Any {
        switch dice.int(0...11) {
        case 0: return NSNull()
        case 1: return dice.pick([true, false])
        case 2: return dice.pick([-1, 0, 5, Int.max, Int.min, 1441])
        case 3: return dice.pick([1e300, -1e300, 0.5, -0.0, 1e18])
        case 4: return dice.pick(["", "5", "21:45", "25:00", "-1", "0x10", "true", "\u{0}", "٣", "2026-12-28T20:00:00Z", String(repeating: "9", count: 400)])
        case 5: return [Any]()
        case 6: return [junk()]
        case 7: return ["field": junk(), "value": junk(), "effectiveAt": junk()]
        case 8: return [["field": dice.pick(settableFields), "value": junk(), "effectiveAt": "2026-12-28T20:00:00Z"]]
        case 9: return dice.int(0...1440)
        default: return String(dice.int(0...1440))
        }
    }
    func json(_ o: Any) -> String { (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .fragmentsAllowed])).map { String(decoding: $0, as: UTF8.self) } ?? "\(o)" }

    func files() {
        for _ in 0..<(1500 * rounds) {
            var good = config(); good.words = dice.int(1...10_000); good.youtubeMinutes = dice.chance(50) ? dice.int(0...1440) : nil
            good.pending = dice.chance(50) ? [.init(field: "words", value: "1", effectiveAt: Date(timeIntervalSince1970: 1_798_700_000))] : []
            var st = State(); st.extendedEnd = Date(timeIntervalSince1970: 1_798_700_000); st.manualLockStart = dice.chance(50) ? Date(timeIntervalSince1970: 1_798_600_000) : nil
            let data = try! Store.enc.encode(good)
            // Values of any kind in any field, on top of the good ones
            var o = try! JSONSerialization.jsonObject(with: data) as! [String: Any], hurt: Set<String> = []
            for _ in 0..<dice.int(1...4) { let k = dice.pick(settableFields + ["pending"]); hurt.insert(k); if dice.chance(30) { o[k] = nil } else { o[k] = junk() } }
            attempt("a file: \(json(o))")
            let bad = Data(json(o).utf8); o = try! JSONSerialization.jsonObject(with: bad) as! [String: Any]
            let r = Store.config(Fields("config.json", bad, copy: data)), c = r.value
            for f in settableFields where !hurt.contains(f) { rule(c.get(f) == good.get(f) || f == "screenEnd", "good values survive", "\(f) in \(json(o))") }
            for f in settableFields where f != "screenEnd" {
                rule(c.get(f) == "" || valid(f, c.get(f)!) != nil, "only valid values get in", "\(f) in \(json(o))")
                if let most = ranges[f]?.upperBound, let n = Fields.int(o[f] ?? NSNull()), n > most { rule(c.get(f) == String(most), "a number too large counts as the largest", "\(f) in \(json(o))") }
                else if Fields.setting(f, o[f] ?? NSNull()) == nil { rule(c.get(f) == good.get(f), "a bad or missing value is what it was", "\(f) in \(json(o))") }
            }
            for f in settableFields { if let n = Int(c.get(f) ?? "") { rule((f == "words" ? 1 : 0)...86_400 ~= n, "no number is below nothing or more than a day", "\(f) in \(json(o))") } }
            rule(c.pending.allSatisfy { valid($0.field, $0.value) != nil }, "only valid changes wait", json(o))
            // Cut off anywhere, or one byte flipped
            var cut = data; if dice.chance(50) { cut = data.prefix(dice.int(0...(data.count - 1))) } else { cut[dice.int(0...(data.count - 1))] = UInt8(dice.int(0...255)) }
            attempt("a file: \(cut.base64EncodedString())")
            let half = Store.config(Fields("config.json", cut, copy: data)).value
            if (try? JSONSerialization.jsonObject(with: cut)) as? [String: Any] == nil { rule(half == good, "a damaged file is what was saved last", String(decoding: cut, as: UTF8.self)) }
            _ = phase(half, st, now: Date(timeIntervalSince1970: 1_798_700_000), cal: .current)
            let sd = try! Store.enc.encode(st)
            rule(Store.state(Fields("state.json", sd.prefix(dice.int(0...(sd.count - 3))), copy: sd)).value == st, "a damaged state is what was saved last", "\(st)")
        }
    }

    // MARK: Saving fails

    /// Whoever typed the words gets the free minutes, also when nothing can be saved, and then it locks again.
    func unsaved() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("momban-full-\(UUID().uuidString)"), store = Store(dir: dir)
        func writable(_ on: Bool) { try! FileManager.default.setAttributes([.posixPermissions: on ? 0o755 : 0o555], ofItemAtPath: dir.path) }
        defer { writable(true); try? FileManager.default.removeItem(at: dir) }
        var cal = Calendar(identifier: .gregorian), typed = 0, again = 0
        for _ in 0..<(150 * rounds) {
            cal.timeZone = TimeZone(identifier: dice.pick(zones))!
            var c = config(); c.freeMinutes = dice.int(1...120)
            var now = moment(cal.timeZone), before = State()
            if case .free(let at, _) = phase(c, before, now: now, cal: cal) { now = at }
            guard case .locked(let end) = phase(c, before, now: now, cal: cal) else { continue }
            now += Double(dice.int(0...Int(end.timeIntervalSince(now) - 1)))
            if dice.chance(50) { _ = lockNow(c, &before, now: now, cal: cal) }
            func what() -> String { "\(c.start)-\(c.end), screen \(c.screenEnd ?? "-"), \(c.freeMinutes) minutes free, typed at \(ISO8601DateFormatter().string(from: now)) in \(cal.timeZone.identifier)" }
            try! store.save(before)
            before = store.loadState() // whole seconds
            writable(false); defer { writable(true) }
            var app = Pressed(), s = app.state(store)
            func locked(_ at: Date) -> Bool { if case .locked = phase(c, app.state(store), now: at, cal: cal) { return true }; return false }
            rule(locked(now), "locked before the words are typed", what())
            earlyUnlock(c, &s, now: now); app.save(s, store); typed += 1
            rule(store.loadState() == before, "this test can't save", what())
            let relock = now.addingTimeInterval(Double(c.freeMinutes) * 60)
            for at in [now, now.addingTimeInterval(relock.timeIntervalSince(now) * Double(dice.int(1...99)) / 100), relock.addingTimeInterval(-1)] {
                rule(!locked(at), "the words open the lock, also when nothing can be saved", what() + ", at \(at)")
            }
            if relock < end { again += 1; rule(locked(relock), "and it locks again after the free minutes", what()) }
            writable(true)
            now += 1; guard now < end else { continue }
            _ = lockNow(c, &before, now: now, cal: cal); try! store.save(before)
            rule(locked(now), "a lock from somewhere else counts", what())
        }
        rule(typed > 100 * rounds && again > 50 * rounds, "enough nights were opened", "\(typed), \(again)")
    }

    // MARK: Chrome

    func chrome() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("momban-random-\(UUID().uuidString)"), store = Store(dir: dir)
        defer { try? FileManager.default.removeItem(at: dir) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        var now = Date(timeIntervalSince1970: 1_798_700_000), used: [String: Int] = [:], limits: [String: Int] = [:]
        for _ in 0..<(300 * rounds) {
            now += Double(dice.int(0...7200))
            let day = dayKey(now, cal)
            var m: [String: Any] = ["type": dice.pick(["sync", "sync", "set", "?"]), "day": day, "version": "1"]
            m["limits"] = ["ytMaxMinutes": dice.int(1...200), "maxMinutes": junk(), "maxPosts": dice.int(1...200)]
            m["youtube"] = ["usedMs": dice.chance(20) ? junk() : dice.int(0...3_600_000)]
            m["linkedin"] = ["usedMs": dice.int(0...3_600_000), "posts": dice.chance(20) ? junk() : dice.int(0...50), "paused": junk()]
            m["field"] = dice.pick(["ytMaxMinutes", "maxPosts", "maxMinutes", "words", "enabled"]); m["value"] = dice.chance(30) ? junk() : dice.int(0...200)
            if dice.chance(20) { m[dice.pick(["type", "day", "version", "limits", "youtube", "linkedin", "field", "problems"])] = junk() }
            attempt("a message from Chrome: \(json(m))")
            let was = store.loadConfig(), r = handleHostMessage(m, store: store, now: now, cal: cal), c = store.loadConfig()
            rule(JSONSerialization.isValidJSONObject(r) && r["ok"] as? Bool == true, "every message gets an answer", json(m))
            rule(store.problems().isEmpty, "a message never damages a file", json(m))
            for f in settableFields where !browserFields.contains(where: { $0.cfg == f }) { rule(c.get(f) == was.get(f), "Chrome changes only its own limits", json(m)) }
            for f in browserFields {
                let v = Int(c.get(f.cfg)!)
                if let v, let o = limits[f.cfg] { rule(v <= o || was.pending.contains { $0.field == f.cfg && $0.effectiveAt <= now }, "a limit gets higher only after 24 hours", json(m)) }
                limits[f.cfg] = v
            }
            let b = store.loadBrowser()
            for (k, v) in ["yt": b.youtubeUsedMs, "li": b.linkedinUsedMs, "posts": b.linkedinPosts] {
                if b.day == day { rule(v >= used[k + day] ?? 0, "what was used today never gets less", json(m)); used[k + day] = v }
                rule(v >= 0, "used is never negative", json(m))
            }
            if b.day != day { used = [:] } // a message from another day begins to count anew
        }
        // Bytes instead of messages
        for _ in 0..<(300 * rounds) {
            var bytes = Data((0..<dice.int(0...40)).map { _ in UInt8(dice.int(0...255)) })
            if dice.chance(70) { var n = UInt32(dice.pick([0, 1, bytes.count, bytes.count + 1, 1 << 20, Int(UInt32.max)])).littleEndian; bytes = Data(bytes: &n, count: 4) + bytes }
            attempt("bytes from Chrome: \(bytes.base64EncodedString())")
            let p = Pipe(); p.fileHandleForWriting.write(bytes); try? p.fileHandleForWriting.close()
            _ = readNativeMessage(p.fileHandleForReading)
        }
    }

    // MARK: Words

    /// Type them as people do: with blanks between them, capitals and a wrong key now and then.
    func typing() {
        for _ in 0..<(200 * rounds) {
            let words = (0..<dice.int(1...8)).map { _ in dice.pick(wordList) }
            var i = 0, typed = "", wrong = 0, missed = 0
            func press(_ ch: Character) {
                guard i < words.count else { return }
                switch stroke(ch, typed: typed, word: words[i]) {
                case .letter(let t): typed = t
                case .finished: i += 1; typed = ""
                case .wrong: wrong += 1
                case .nothing: break
                }
            }
            for w in words {
                for ch in w { if dice.chance(5) { press("#"); missed += 1 }; press(dice.chance(10) && ch != "ß" ? Character(ch.uppercased()) : ch) }
                if dice.chance(60) { press(dice.pick([" ", "\r", "\t"])) }
            }
            rule(i == words.count && wrong == missed, "the words open the lock, and only the wrong keys are wrong", words.joined(separator: " "))
        }
    }
}

func randomInputs(seed: Int, rounds: Int) {
    let began = Date()
    for s in [SIGTRAP, SIGILL, SIGABRT, SIGSEGV] { signal(s) { n in // a crash says what it was trying
        let head = "FAIL the program stopped while trying "; write(1, head, strlen(head)); write(1, trying!, strlen(trying!)); write(1, "\n", 1); _exit(1) } }
    let r = RandomTests(seed: seed, rounds: rounds)
    let parts: [(String, (RandomTests) -> Void)] = [("times", { $0.times() }), ("settings", { $0.settings() }), ("files", { $0.files() }), ("unsaved", { $0.unsaved() }), ("Chrome", { $0.chrome() }), ("typing", { $0.typing() })]
    for (name, run) in parts { let t = Date(); run(r); if verbose { print("  random \(name): \(String(format: "%.1f", Date().timeIntervalSince(t))) s") } }
    for s in [SIGTRAP, SIGILL, SIGABRT, SIGSEGV] { signal(s, SIG_DFL) }
    print("random inputs: seed \(seed), \(rounds) round(s) in \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
}
