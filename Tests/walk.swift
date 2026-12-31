import Foundation

// Walks through every sequence of actions, up to a depth, on the real functions of Sources/Core and checks the
// rules after each one. Breadth first, so the sequence it prints is a shortest one. A new action goes into
// `actions`, a new rule into `step` or `look`; `Reached` makes sure that the walk gets to where the rules matter.

struct World: Hashable {
    var cfg: Config
    var st = State()
    var now: Date
    // What only the test remembers:
    var extendedAt: Date? = nil   // the last +5, until the screen has been locked
    var handEnd: Date? = nil      // when the night ends that was started by hand
}

enum Act: Equatable {
    case set(String, String), wait, minute, sleep(Int), extend, lock, type
    case clock(Int), zone(String)     // the user turns the Mac's own clock: only in the walks marked `system`
    var name: String {
        switch self {
        case .set(let f, let v): return "set \(f) \(v)"
        case .wait: return "wait for the next event"
        case .minute: return "wait 1 min"
        case .sleep(let h): return "sleep \(h) h"
        case .extend: return "+5"
        case .lock: return "lock now"
        case .type: return "type the words"
        case .clock(let h): return "turn the clock by \(h) h"
        case .zone(let z): return "time zone \(z)"
        }
    }
}

struct Walk {
    var name: String, from: String, zone = "Europe/Berlin", start = Config(), depth: Int, actions: [Act], system = false
}

/// Places the walks must have been to. A walk that never sees a locked night proves nothing.
enum Reached: String, CaseIterable { case locked, unlocked, extendedNight, byHandBeforeTheNight, screenFreeAtNight, changeDueWhileLocked, changeApplied, refused, timesCompared }
struct WalkResult { var states = 0, steps = 0, reached: [String: Int] = [:], broken: [(rule: String, path: String)] = [] }

typealias Spans = [ClosedRange<Double>]
/// What of `a` is not covered by `b`, more than a second of it.
func missing(_ a: Spans, in b: Spans) -> Spans {
    a.flatMap { r -> Spans in
        var rest = [r]
        for c in b { rest = rest.flatMap { x -> Spans in
            if c.upperBound <= x.lowerBound || c.lowerBound >= x.upperBound { return [x] }
            return (c.lowerBound > x.lowerBound ? [x.lowerBound...c.lowerBound] : []) + (c.upperBound < x.upperBound ? [c.upperBound...x.upperBound] : [])
        } }
        return rest
    }.filter { $0.upperBound - $0.lowerBound > 1 }
}
func overlap(_ a: Spans, _ b: Spans) -> Spans {
    a.flatMap { x in b.compactMap { y in
        let lo = max(x.lowerBound, y.lowerBound), hi = min(x.upperBound, y.upperBound)
        return lo < hi ? lo...hi : nil
    } }
}

/// Start, free screen and end in this order, counted from noon, now and when the waiting changes land. Only for such
/// nights stricter and looser are what they say: each time is compared by itself (the owner's decision of 31 Dec 2026).
func ordinary(_ c: Config) -> Bool {
    c.steps().allSatisfy { c in
        let s = noonOffset(parseHM(c.start)!), e = noonOffset(parseHM(c.end)!), f = noonOffset(parseHM(c.screenEnd ?? c.end)!)
        return s < f && f <= e
    }
}
/// Is there a moment in the next 24 hours from which on there is no night, where there was one before?
func vanishes(_ old: World, _ new: World) -> Bool {
    func at(_ w: World, _ d: Date) -> Config { w.cfg.steps()[w.cfg.pending.filter { $0.effectiveAt <= d }.count] }
    return ([new.now] + new.cfg.pending.map(\.effectiveAt)).contains { $0 < new.now.addingTimeInterval(86400) && !at(new, $0).hasNight && at(old, $0).hasNight }
}

final class Walker {
    let walk: Walk
    var cal = Calendar(identifier: .gregorian)
    var result = WalkResult()
    var stuck = false
    func saw(_ p: Reached) { result.reached[p.rawValue, default: 0] += 1 }
    init(_ w: Walk) { walk = w; cal.timeZone = TimeZone(identifier: w.zone)! }

    /// When the screen (or the browser) is closed in the next 24 hours if nobody does anything. `waiting`: with the
    /// changes that are waiting, as the app applies them, or by today's settings alone.
    func closed(_ w: World, waiting: Bool) -> (screen: Spans, browser: Spans) {
        let s = closed(w, waiting: waiting, browser: false)
        // With the same end for both, the browser differs only by the free minutes after typing.
        let same = w.cfg.screenEnd == nil && w.st.unlockUntil == nil && !w.cfg.pending.contains { $0.field == "screenEnd" }
        return (s, same ? s : closed(w, waiting: waiting, browser: true))
    }
    private func closed(_ w: World, waiting: Bool, browser: Bool) -> Spans {
        var cfg = w.cfg, x = w.now, out: Spans = []
        let end = w.now.addingTimeInterval(86400)
        if !waiting { cfg.pending = [] }
        for _ in 0..<40 where x < end {
            _ = applyDuePending(&cfg, state: w.st, now: x, cal: cal)
            let due = cfg.pending.map(\.effectiveAt).filter { $0 > x }.min() ?? end
            var c = cfg; if browser { c.screenEnd = nil }
            var next = end, shut = false
            switch phase(c, w.st, now: x, cal: cal) {
            case .off: next = due
            case .free(let at, _): next = min(at, due)
            case .unlocked(let relock, _): next = min(relock, due); shut = browser
            case .locked(let until): next = until; shut = true
            }
            if next <= x { stuck = true; return out }
            next = min(next, end)
            if shut {
                if let l = out.last, l.upperBound == x.timeIntervalSince1970 { out[out.count - 1] = l.lowerBound...next.timeIntervalSince1970 }
                else { out.append(x.timeIntervalSince1970...next.timeIntervalSince1970) }
            }
            x = next
        }
        return out
    }

    struct Key: Hashable { var w: World, zone: String }
    struct Node { var w: World, parent: Int, act: Act?, zone: String, depth: Int, screen: Spans, browser: Spans, promisedScreen: Spans, promisedBrowser: Spans }

    func node(_ w: World, _ parent: Int, _ act: Act?, _ depth: Int) -> Node {
        let all = closed(w, waiting: true), now = w.cfg.pending.isEmpty ? all : closed(w, waiting: false)
        // Promised is what is closed by today's settings and also with the waiting ones: taking back a waiting change is fine.
        return Node(w: w, parent: parent, act: act, zone: cal.timeZone.identifier, depth: depth, screen: all.screen, browser: all.browser,
                    promisedScreen: overlap(all.screen, now.screen), promisedBrowser: overlap(all.browser, now.browser))
    }

    func tick(_ w: inout World, _ broke: inout [String]) {
        let before = phase(w.cfg, w.st, now: w.now, cal: cal)
        let landed = applyDuePending(&w.cfg, state: w.st, now: w.now, cal: cal)
        if landed { saw(.changeApplied) }
        if case .free = before {
            if w.cfg.pending.contains(where: { $0.effectiveAt <= w.now }) { broke.append("a waiting change lands after 24 hours, or as soon as the screen is free") }
        } else if landed { broke.append("a waiting change lands only while the screen is free") }
    }

    /// The next moment at which anything changes.
    func nextEvent(_ w: World) -> Date? {
        var c = w.cfg; c.screenEnd = nil
        var at = w.cfg.pending.map(\.effectiveAt)
        for cfg in [w.cfg, c] {
            switch phase(cfg, w.st, now: w.now, cal: cal) {
            case .off: break
            case .free(let l, _): at += [l, l.addingTimeInterval(-Double(cfg.extendWindowMinutes) * 60)]
            case .unlocked(let r, let e): at += [r, e]
            case .locked(let u): at.append(u)
            }
        }
        return at.filter { $0 > w.now }.min()
    }

    func locked(_ w: World) -> Bool { if case .locked = phase(w.cfg, w.st, now: w.now, cal: cal) { return true }; return false }

    /// One action; nil if it changes nothing or can't be done here. `broke` gets the rules it broke by itself.
    func step(_ from: World, _ a: Act, _ broke: inout [String]) -> World? {
        var w = from
        switch a {
        case .set(let f, let v):
            let was = w.cfg
            switch requestChange(&w.cfg, field: f, value: v, now: w.now) {
            case .applied: if w.cfg.get(f) != v { broke.append("stricter applies at once") }
            case .pending(let at):
                var rest = w.cfg; rest.pending = was.pending
                if rest != was { broke.append("a looser setting changes nothing yet") }
                if at.timeIntervalSince(w.now) < 86400 { broke.append("looser waits 24 hours") }
            case .unchanged: break
            case .invalid: saw(.refused); if w.cfg != was { broke.append("a refused setting changes nothing") }
            }
        case .wait: guard let n = nextEvent(w) else { return nil }; w.now = n; tick(&w, &broke)
        case .minute: w.now += 60; tick(&w, &broke)
        case .sleep(let h): w.now += Double(h) * 3600; tick(&w, &broke)
        case .extend:
            let l = locked(w)
            guard case .ok = extend(w.cfg, &w.st, now: w.now, cal: cal) else { return nil }
            if l { broke.append("no +5 while locked") }
            if let e = from.extendedAt, abs(w.now.timeIntervalSince(e)) < 43200 { // the clock may have gone back by days
                broke.append("one +5 per evening") }
            w.extendedAt = w.now
        case .lock:
            let until = lockNow(w.cfg, &w.st, now: w.now, cal: cal) // the app keeps the state also when nothing was locked
            if until != nil {
                var full = w.cfg; full.screenEnd = nil
                if case .locked(let e) = phase(full, w.st, now: w.now, cal: cal) { w.handEnd = max(e, w.handEnd ?? e) }
            }
        case .type: guard locked(w) else { return nil }; earlyUnlock(w.cfg, &w.st, now: w.now)
        case .clock(let h): w.now += Double(h) * 3600; tick(&w, &broke)
        case .zone(let z): cal.timeZone = TimeZone(identifier: z)!; tick(&w, &broke)
        }
        if locked(w) { w.extendedAt = nil }
        return w
    }

    /// The rules for a state by itself.
    func look(_ n: Node) -> [String] {
        let w = n.w
        var broke: [String] = []
        if stuck { broke.append("time goes on"); stuck = false }
        let p = phase(w.cfg, w.st, now: w.now, cal: cal)
        let night = runningNight(w.cfg, w.st, now: w.now, cal: cal)
        switch p {
        case .locked(let until):
            saw(.locked)
            if w.st.extendedNight != nil { saw(.extendedNight) }
            if w.cfg.pending.contains(where: { $0.effectiveAt <= w.now }) { saw(.changeDueWhileLocked) }
            if until.timeIntervalSince(w.now) > 25 * 3600 { broke.append("free again by the end of the night") }
            // Even a night that begins again the moment it ends would be a trap.
            var c = w.cfg; c.pending = []
            if case .locked = phase(c, w.st, now: until, cal: cal), (w.handEnd ?? until) <= until { broke.append("free again by the end of the night") }
            if let e = w.handEnd, let s = currentOrNextNight(w.cfg, now: w.now, cal: cal)?.start {
                if w.now < s { if w.now >= e { broke.append("a lock by hand ends with its night") } else { saw(.byHandBeforeTheNight) } }
            }
            if night == nil { broke.append("locked only at night") }
        case .free(let at, _):
            if night != nil { saw(.screenFreeAtNight) }
            var c = w.cfg; c.pending = []
            if case .free = phase(c, w.st, now: at, cal: cal) { broke.append("locks when it says it will") }
        case .unlocked(let relock, let end):
            saw(.unlocked)
            if relock > end { broke.append("free again by the end of the night") }
        case .off: break
        }
        if (browserNight(w.cfg, w.st, now: w.now, cal: cal) != nil) != (n.browser.first?.lowerBound == w.now.timeIntervalSince1970) { broke.append("the browser is closed from the lock until the end of the night, also after typing") }
        let c = Store.config(Fields("config.json", try? Store.enc.encode(w.cfg))), s = Store.state(Fields("state.json", try? Store.enc.encode(w.st)))
        if c.value != w.cfg || s.value != w.st || !(c.problems + s.problems).isEmpty { broke.append("saving and loading changes nothing") }
        return broke
    }

    func run() -> WalkResult {
        let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"
        let first = World(cfg: walk.start, now: f.date(from: walk.from)!)
        var nodes = [node(first, -1, nil, 0)], seen: Set<Key> = [Key(w: first, zone: walk.zone)], i = 0
        func path(_ i: Int, _ last: Act?) -> String {
            var out: [String] = [], j = i
            while j >= 0 {
                f.timeZone = TimeZone(identifier: nodes[j].zone)!
                out.insert((nodes[j].act.map { "\($0.name)  → " } ?? "start: ") + f.string(from: nodes[j].w.now), at: 0); j = nodes[j].parent
            }
            return (out + (last.map { [$0.name] } ?? [])).joined(separator: "\n      ")
        }
        func fail(_ rule: String, _ p: @autoclosure () -> String) {
            if !result.broken.contains(where: { $0.rule == rule }) { result.broken.append((rule, p())) }
        }
        for r in look(nodes[0]) { fail(r, path(0, nil)) }
        while i < nodes.count {
            let n = nodes[i]
            for a in walk.actions where n.depth < walk.depth {
                cal.timeZone = TimeZone(identifier: n.zone)!
                var broke: [String] = []
                guard let w = step(n.w, a, &broke) else { continue }
                result.steps += 1
                for r in broke { fail(r, path(i, a)) }
                let known = !seen.insert(Key(w: w, zone: cal.timeZone.identifier)).inserted
                if known, w.now != n.w.now || w == n.w { continue }
                let m = node(w, i, a, n.depth + 1)
                // The heart: nothing but typing makes tonight, or a night in less than 24 hours, any looser.
                var comparable = true
                if case .set(let f, _) = a, timeFields.contains(f) {
                    comparable = ordinary(n.w.cfg) && ordinary(w.cfg)
                    if comparable, w.cfg != n.w.cfg { saw(.timesCompared) }
                    if vanishes(n.w, w) { fail("no night at all always waits 24 hours", path(i, a)) }
                }
                // Whatever is due before the lock lands before it, also during the five minutes of a +5.
                if a == .extend, n.w.cfg.pending.contains(where: { $0.effectiveAt.timeIntervalSince(n.w.now) < 86400 }) { comparable = false }
                let clockPutBack = a == .lock && (n.w.handEnd ?? n.w.now).timeIntervalSince(n.w.now) > 26 * 3600
                if w.now == n.w.now, cal.timeZone.identifier == n.zone, !clockPutBack, comparable {
                    let screen = missing(n.promisedScreen, in: m.screen), browser = missing(n.promisedBrowser, in: m.browser)
                    var allowed = 0.0
                    if a == .extend { allowed = Double(([n.w.cfg.extendMinutes] + n.w.cfg.pending.filter { $0.field == "extendMinutes" }.map { Int($0.value)! }).max()!) * 60 }
                    if a == .type { allowed = Double(n.w.cfg.freeMinutes) * 60 }
                    let lost = screen.reduce(0) { $0 + $1.upperBound - $1.lowerBound }
                    if lost > allowed { fail("nothing gets looser in less than 24 hours", path(i, a)) }
                    if a != .extend, !browser.isEmpty { fail("the browser stays closed for the whole night", path(i, a)) }
                }
                if known { continue }
                nodes.append(m)
                for r in look(m) { fail(r, path(nodes.count - 1, nil)) }
            }
            i += 1
        }
        result.states = nodes.count
        return result
    }
}

func cfgWith(_ f: (inout Config) -> Void) -> Config { var c = Config(); f(&c); return c }

func allWalks(deeper: Int) -> [Walk] {
    let time: [Act] = [.wait, .minute, .sleep(10)], all: [Act] = time + [.extend, .lock, .type]
    func sets(_ f: String, _ v: [String]) -> [Act] { v.map { .set(f, $0) } }
    let numbers = sets("words", ["1", "300"]) + sets("freeMinutes", ["0", "1440"]) + sets("extendMinutes", ["0", "60"]) + sets("extendWindowMinutes", ["0", "1440"])
    let edges = sets("start", ["00:02", "23:59", "13:00"]) + sets("end", ["06:00", "13:30", "23:59"])
    var w = [
        Walk(name: "an evening", from: "2026-12-28 21:30", depth: 5, actions: all + sets("start", ["21:15", "22:30"]) + sets("end", ["05:00", "07:00"])),
        Walk(name: "an evening with a change that lands tonight", from: "2026-12-28 21:40", start: cfgWith { $0.pending = [.init(field: "start", value: "22:30", effectiveAt: Date(timeIntervalSince1970: 1_798_490_760))] }, depth: 4, actions: all + sets("start", ["21:15", "21:45", "23:00"])),
        Walk(name: "an evening, screen free early", from: "2026-12-28 21:30", start: cfgWith { $0.screenEnd = "23:30" }, depth: 5, actions: all + sets("screenEnd", ["22:00", "01:00", "21:00"]) + sets("end", ["05:00"]) + sets("start", ["20:50", "23:45"])),
        Walk(name: "numbers and off", from: "2026-12-28 21:41", depth: 4, actions: all + numbers + sets("enabled", ["false", "true"])),
        Walk(name: "every pair of times", from: "2026-12-28 12:30", depth: 4, actions: [.wait, .sleep(10)] + sets("start", ["21:45", "06:00", "13:00", "23:00"]) + sets("end", ["21:45", "06:00", "13:00", "05:00"]) + sets("screenEnd", ["21:50", "23:30", "06:00"])),
        Walk(name: "a night after midnight", from: "2026-12-28 23:55", start: cfgWith { $0.start = "00:02" }, depth: 5, actions: all + edges),
        Walk(name: "limits in Chrome", from: "2026-12-28 21:40", start: cfgWith { $0.screenEnd = "23:30"; $0.youtubeMinutes = 60 }, depth: 4, actions: time + sets("youtubeMinutes", ["30", "90"]) + sets("linkedinMinutes", ["20"]) + sets("linkedinPosts", ["20"]) + sets("enabled", ["false"]) + sets("dimSeconds", ["-1", "10", "90"]) + sets("warnMinutes", ["10", "60"])),
        Walk(name: "the clocks change, system settings", from: "2027-03-27 21:30", depth: 4, actions: all + [.clock(3), .clock(-3), .clock(24), .clock(-24), .zone("America/New_York"), .zone("Asia/Kolkata"), .zone("Europe/Berlin")] + sets("start", ["22:30", "20:30"]), system: true),
    ]
    for (zone, day) in [("Europe/Berlin", "2027-03-27"), ("Europe/Berlin", "2027-10-30"), ("Australia/Lord_Howe", "2027-10-02"), ("Africa/Cairo", "2027-04-29")] {
        w.append(Walk(name: "the clocks change, \(zone) \(day)", from: "\(day) 21:41", zone: zone, start: cfgWith { $0.start = "02:00"; $0.end = "02:30" }, depth: 4,
                      actions: all + sets("start", ["21:45", "02:00", "00:00"]) + sets("end", ["06:00", "03:00", "02:30"]) + sets("screenEnd", ["02:30"])))
    }
    for i in w.indices { w[i].depth += deeper }
    return w
}

/// Each walk is a process of its own: threads in one process wait for each other in Foundation's calendar.
struct Report: Codable { var states = 0, steps = 0, seconds = 0.0, reached: [String: Int] = [:], broken: [[String]] = [] }
func walkAlone(_ i: Int, deeper: Int) {
    let began = Date(), r = Walker(allWalks(deeper: deeper)[i]).run()
    let report = Report(states: r.states, steps: r.steps, seconds: Date().timeIntervalSince(began), reached: r.reached, broken: r.broken.map { [$0.rule, $0.path] })
    FileHandle.standardOutput.write(try! JSONEncoder().encode(report))
}

func walkEverySequence(deeper: Int) {
    let walks = allWalks(deeper: deeper), began = Date()
    let children = walks.indices.map { i -> (Process, Pipe) in
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); p.arguments = ["--walk", String(i), "--deeper", String(deeper)]; p.standardOutput = out
        try! p.run()
        return (p, out)
    }
    var reached: [String: Int] = [:], states = 0, steps = 0
    for (w, (p, out)) in zip(walks, children) {
        let data = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        guard let r = try? JSONDecoder().decode(Report.self, from: data) else { check(false, "walk \"\(w.name)\" crashed (signal \(p.terminationStatus)): build/momban-tests --walk shows it"); continue }
        for b in r.broken { check(false, "walk \"\(w.name)\" breaks the rule \"\(b[0])\":\n      \(b[1])") }
        check(r.states > 100, "walk \"\(w.name)\" gets nowhere: \(r.states) states")
        for place in Reached.allCases { reached[place.rawValue, default: 0] += r.reached[place.rawValue] ?? 0 }
        states += r.states; steps += r.steps
        if verbose { print("  \(w.name): \(r.states) states, \(r.steps) steps, \(String(format: "%.1f", r.seconds)) s") }
    }
    if verbose { print("  \(reached)") }
    let never = reached.filter { $0.value == 0 }.map(\.key).sorted()
    check(never.isEmpty, "the walks never reach: \(never.joined(separator: ", "))")
    print("walk: \(states) states, \(steps) steps in \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
}
