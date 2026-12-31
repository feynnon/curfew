import Foundation

// MARK: - Config

public struct Config: Codable, Hashable {
    public var enabled: Bool = true
    public var start: String = "21:45"      // Nachtruhe start, local time
    public var end: String = "06:00"        // Nachtruhe end
    public var words: Int = 40              // words to type for an early unlock
    public var freeMinutes: Int = 30        // free time after typing
    public var warnMinutes: Int = 30        // countdown pill shows this long before
    public var extendMinutes: Int = 5       // the once-per-evening extension
    public var extendWindowMinutes: Int = 5 // offered only in the last N minutes
    public var dimSeconds: Int = 60         // screen dims this long before the lock
    public var pending: [Pending] = []      // loosening changes, waiting 24 h
    // Browser limits, enforced by the Chrome extension (nil = not set yet; the extension's own
    // values are adopted on its first sync).
    // The screen lock may end before the Nachtruhe does (agents' night runs on the real screen).
    // nil = at `end`. The browser block always lasts until `end`.
    public var screenEnd: String? = nil
    public var youtubeMinutes: Int? = nil   // YouTube watch time per day
    public var linkedinMinutes: Int? = nil  // LinkedIn feed time per day
    public var linkedinPosts: Int? = nil    // LinkedIn feed posts per day

    public init() {}

    public struct Pending: Codable, Hashable {
        public var field: String
        public var value: String
        public var effectiveAt: Date
    }
}

public let looseningDelay: TimeInterval = 24 * 3600

public func parseHM(_ s: String) -> Int? {
    let p = s.split(separator: ":", omittingEmptySubsequences: false)
    guard p.count == 2, p.allSatisfy({ (1...2).contains($0.count) && $0.utf8.allSatisfy { (48...57).contains($0) } }),
          let h = Int(p[0]), let m = Int(p[1]), h < 24, m < 60 else { return nil }
    return h * 60 + m
}
public func fmtHM(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }

// Offsets from noon, so a night block that crosses midnight compares in order.
func noonOffset(_ m: Int) -> Int { (m - 720 + 1440) % 1440 }

/// What a setting may be. Without an upper end one large number stops the app, and with it the lock.
let ranges: [String: ClosedRange<Int>] = [
    "words": 1...10_000, "freeMinutes": 0...1440, "warnMinutes": 0...1440, "extendMinutes": 0...1440, "extendWindowMinutes": 0...1440,
    "dimSeconds": 0...86_400, "youtubeMinutes": 0...1440, "linkedinMinutes": 0...1440, "linkedinPosts": 0...1440,
]

/// The value as it is kept ("6:00" is 06:00), or nil if the setting can't have it.
public func valid(_ field: String, _ value: String) -> String? {
    switch field {
    case "start", "end", "screenEnd": return parseHM(value).map(fmtHM)
    case "enabled": return Bool(value).map(String.init)
    default: return Int(value).flatMap { ranges[field]?.contains($0) == true ? String($0) : nil }
    }
}

public enum Strictness { case tighter, looser, same }

/// Is changing `field` from `old` to `new` stricter (applies now) or looser (waits 24 h)?
public func compare(field: String, old: String, new: String) -> Strictness? {
    if old == new { return .same }
    switch field {
    case "start":
        guard let o = parseHM(old), let n = parseHM(new) else { return nil }
        return noonOffset(n) < noonOffset(o) ? .tighter : .looser
    case "end":
        guard let o = parseHM(old), let n = parseHM(new) else { return nil }
        return noonOffset(n) > noonOffset(o) ? .tighter : .looser
    case "screenEnd":
        guard let n = parseHM(new) else { return nil }
        guard let o = parseHM(old) else { return .looser } // from "until end" to earlier
        return noonOffset(n) > noonOffset(o) ? .tighter : .looser
    case "words", "warnMinutes", "dimSeconds":
        guard let o = Int(old), let n = Int(new) else { return nil }
        return n > o ? .tighter : .looser
    case "youtubeMinutes", "linkedinMinutes", "linkedinPosts":
        guard let n = Int(new) else { return nil }
        guard let o = Int(old) else { return .tighter } // first value: adopt
        return n < o ? .tighter : .looser
    case "freeMinutes", "extendMinutes", "extendWindowMinutes":
        guard let o = Int(old), let n = Int(new) else { return nil }
        return n < o ? .tighter : .looser
    case "enabled":
        guard let o = Bool(old), let n = Bool(new) else { return nil }
        return (n && !o) ? .tighter : .looser
    default: return nil
    }
}

extension Config {
    /// These settings from today on, step by step as the waiting changes land.
    func steps(without field: String? = nil) -> [Config] {
        var c = self
        return [c] + pending.sorted { $0.effectiveAt < $1.effectiveAt }.map { p in if p.field != field { c.setRaw(p.field, p.value) }; return c }
    }
    var hasNight: Bool { parseHM(start) != parseHM(end) }
    /// Is this time after the start and not after the end?
    func contains(_ time: String) -> Bool {
        guard let s = parseHM(start), let e = parseHM(end), let t = parseHM(time) else { return false }
        let into = (t - s + 1440) % 1440
        return into > 0 && into <= (e - s + 1440) % 1440
    }
}
/// Would there be no night any more, now or when a waiting change lands, although there is one today? That always waits.
func endsNights(_ cfg: Config, field: String, value: String) -> Bool {
    var new = cfg; new.setRaw(field, value)
    return zip(cfg.steps(), new.steps(without: field)).contains { $0.hasNight && !$1.hasNight }
}

public let settableFields = ["start", "end", "words", "freeMinutes", "warnMinutes", "extendMinutes", "extendWindowMinutes", "dimSeconds", "enabled", "screenEnd", "youtubeMinutes", "linkedinMinutes", "linkedinPosts"]

extension Config {
    public func get(_ f: String) -> String? {
        switch f {
        case "start": return start
        case "end": return end
        case "words": return String(words)
        case "freeMinutes": return String(freeMinutes)
        case "warnMinutes": return String(warnMinutes)
        case "extendMinutes": return String(extendMinutes)
        case "extendWindowMinutes": return String(extendWindowMinutes)
        case "dimSeconds": return String(dimSeconds)
        case "enabled": return String(enabled)
        case "screenEnd": return screenEnd ?? end
        case "youtubeMinutes": return youtubeMinutes.map(String.init) ?? ""
        case "linkedinMinutes": return linkedinMinutes.map(String.init) ?? ""
        case "linkedinPosts": return linkedinPosts.map(String.init) ?? ""
        default: return nil
        }
    }
    public mutating func setRaw(_ f: String, _ v: String) {
        switch f {
        case "start": start = v
        case "end": end = v
        case "words": words = Int(v) ?? words
        case "freeMinutes": freeMinutes = Int(v) ?? freeMinutes
        case "warnMinutes": warnMinutes = Int(v) ?? warnMinutes
        case "extendMinutes": extendMinutes = Int(v) ?? extendMinutes
        case "extendWindowMinutes": extendWindowMinutes = Int(v) ?? extendWindowMinutes
        case "dimSeconds": dimSeconds = Int(v) ?? dimSeconds
        case "enabled": enabled = Bool(v) ?? enabled
        case "screenEnd": screenEnd = parseHM(v) == nil ? screenEnd : v
        case "youtubeMinutes": youtubeMinutes = Int(v) ?? youtubeMinutes
        case "linkedinMinutes": linkedinMinutes = Int(v) ?? linkedinMinutes
        case "linkedinPosts": linkedinPosts = Int(v) ?? linkedinPosts
        default: break
        }
    }
}

public enum SetResult: Equatable {
    case applied
    case pending(Date)
    case unchanged
    case invalid(String)
}

/// The ratchet. Stricter applies now; looser waits 24 h (and never lands inside a running block).
public func requestChange(_ cfg: inout Config, field: String, value: String, now: Date) -> SetResult {
    guard settableFields.contains(field), let old = cfg.get(field) else { return .invalid("Unbekannte Einstellung: \(field)") }
    guard let value = valid(field, value), var kind = compare(field: field, old: old, new: value) else { return .invalid("Ungültiger Wert für \(field): \(value)") }
    // Outside the night it would mean nothing, and the screen would stay locked until the end.
    if field == "screenEnd", value != old, !cfg.steps().contains(where: { $0.contains(value) }) {
        return .invalid("\(value) liegt nicht in der Nachtruhe (\(cfg.start)–\(cfg.end)).")
    }
    if endsNights(cfg, field: field, value: value) { kind = .looser }
    switch kind {
    case .same:
        cfg.pending.removeAll { $0.field == field }
        return .unchanged
    case .tighter:
        cfg.setRaw(field, value)
        cfg.pending.removeAll { $0.field == field }
        return .applied
    case .looser:
        let at = now.addingTimeInterval(looseningDelay)
        if !endsNights(cfg, field: field, value: old) { cfg.pending.removeAll { $0.field == field } }
        cfg.pending.append(.init(field: field, value: value, effectiveAt: at))
        return .pending(at)
    }
}

/// Applies pending changes that are due, but never while a block is running or about to.
public func applyDuePending(_ cfg: inout Config, state: State, now: Date, cal: Calendar = .current) -> Bool {
    let due = cfg.pending.filter { $0.effectiveAt <= now }
    if due.isEmpty { return false }
    switch phase(cfg, state, now: now, cal: cal) {
    case .free: break
    default: return false
    }
    for p in due { cfg.setRaw(p.field, p.value) }
    cfg.pending.removeAll { $0.effectiveAt <= now }
    return true
}

// MARK: - State

public struct State: Codable, Hashable {
    public var unlockUntil: Date? = nil       // early unlock: free until
    public var extendedNight: String? = nil   // night key that used its +5
    public var extendedEnd: Date? = nil       // when that night ended, as it was then
    public var manualLockStart: Date? = nil   // "Jetzt sperren": block started early
    public var manualLockEnd: Date? = nil     // when the night it was pressed for ended, as it was then
    public init() {}
}

// MARK: - Schedule

public struct Night: Equatable {
    public var key: String
    public var start: Date   // scheduled start (no extension)
    public var end: Date
}

func dayKey(_ d: Date, _ cal: Calendar) -> String {
    let c = cal.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}

/// A time of day on that day. Where the clocks skip it, the first moment after the gap; where it comes twice, the first.
func at(_ minutes: Int, on day: Date, _ cal: Calendar) -> Date {
    var c = cal.dateComponents([.year, .month, .day], from: day)
    c.hour = minutes / 60; c.minute = minutes % 60
    let d = cal.date(from: c)!, real = cal.dateComponents([.hour, .minute], from: d)
    if real.hour == c.hour, real.minute == c.minute { return d }
    return cal.timeZone.nextDaylightSavingTimeTransition(after: d.addingTimeInterval(-4 * 3600)) ?? d
}

/// The night that is running now, or else the next one. Two equal times are no night. One that lies in the hour the
/// clocks skip begins and ends in the same moment.
public func currentOrNextNight(_ cfg: Config, now: Date, cal: Calendar = .current) -> Night? {
    guard let s = parseHM(cfg.start), let e = parseHM(cfg.end), s != e else { return nil }
    let today = cal.startOfDay(for: now)
    for offset in -1...1 {
        let day = cal.date(byAdding: .day, value: offset, to: today)!
        let start = at(s, on: day, cal), end = at(e, on: e > s ? day : cal.date(byAdding: .day, value: 1, to: day)!, cal)
        if now < end { return Night(key: dayKey(day, cal), start: start, end: end) }
    }
    return nil
}

public enum Phase: Equatable {
    case off
    /// free; lock at `lockAt`. `warn` = the countdown is showing.
    case free(lockAt: Date, warn: Bool)
    /// free after an early unlock; locks again at `relockAt`.
    case unlocked(relockAt: Date, end: Date)
    case locked(until: Date)
}

/// Was something pressed for night `n`, when the night it was pressed for ended at `end`? By time, not by date: a
/// night may move across midnight or get longer after that and is still the same one. (More than a day apart: the Mac's
/// clock was wrong when it was pressed.)
func same(_ n: Night, endedAt end: Date) -> Bool { n.start < end && end.timeIntervalSince(n.end) < 26 * 3600 }

func isExtended(_ state: State, _ n: Night) -> Bool {
    if let e = state.extendedEnd { return same(n, endedAt: e) }
    return state.extendedNight == n.key // an older file
}

public func lockStart(_ cfg: Config, _ state: State, _ n: Night) -> Date {
    isExtended(state, n) ? n.start.addingTimeInterval(TimeInterval(cfg.extendMinutes * 60)) : n.start
}

/// A "Jetzt sperren" counts for the night it was pressed for. It must not reach into the next one, or the whole next
/// day is locked.
func manualStart(_ state: State, _ n: Night, _ cal: Calendar = .current) -> Date? {
    guard let m = state.manualLockStart, m < n.end else { return nil }
    if let e = state.manualLockEnd { return same(n, endedAt: e) ? m : nil }
    guard let before = cal.date(byAdding: .day, value: -1, to: n.end), m >= before else { return nil } // an older file
    return m
}

public func phase(_ cfg: Config, _ state: State, now: Date, cal: Calendar = .current) -> Phase {
    guard cfg.enabled, let n = currentOrNextNight(cfg, now: now, cal: cal) else { return .off }
    let start = min(lockStart(cfg, state, n), manualStart(state, n, cal) ?? .distantFuture)
    let screenOff = screenEndDate(cfg, n, cal) ?? n.end
    if now >= screenOff || start >= screenOff {
        // Screen free again before the Nachtruhe ends; the next lock is tomorrow's.
        guard let next = currentOrNextNight(cfg, now: n.end, cal: cal) else { return .off }
        return .free(lockAt: lockStart(cfg, state, next), warn: false)
    }
    if now < start {
        let warn = now >= start.addingTimeInterval(TimeInterval(-cfg.warnMinutes * 60))
        return .free(lockAt: start, warn: warn)
    }
    if let u = state.unlockUntil, u > now, u > start {
        return .unlocked(relockAt: min(u, screenOff), end: screenOff)
    }
    return .locked(until: screenOff)
}

/// When the screen lock of night `n` ends, if before the Nachtruhe's end.
func screenEndDate(_ cfg: Config, _ n: Night, _ cal: Calendar) -> Date? {
    guard let se = cfg.screenEnd, let m = parseHM(se), let s = parseHM(cfg.start) else { return nil }
    let d = at(m, on: m > s ? n.start : cal.date(byAdding: .day, value: 1, to: n.start)!, cal)
    return d < n.end ? d : nil
}

public enum ExtendResult: Equatable { case ok(Date), notNow(String), used }

public func extend(_ cfg: Config, _ state: inout State, now: Date, cal: Calendar = .current) -> ExtendResult {
    guard case .free(let lockAt, _) = phase(cfg, state, now: now, cal: cal), let n = currentOrNextNight(cfg, now: lockAt, cal: cal) else {
        return .notNow("Gerade läuft keine Sperre an.")
    }
    if isExtended(state, n) { return .used }
    if manualStart(state, n, cal) != nil { return .notNow("Die Sperre wurde von Hand gestartet.") }
    let window = TimeInterval(cfg.extendWindowMinutes * 60)
    if lockAt.timeIntervalSince(now) > window { return .notNow("Nur in den letzten \(cfg.extendWindowMinutes) Minuten möglich.") }
    state.extendedNight = n.key
    state.extendedEnd = n.end
    return .ok(lockStart(cfg, state, n))
}

/// "Jetzt sperren": the night starts now. Always allowed (it is stricter).
public func lockNow(_ cfg: Config, _ state: inout State, now: Date, cal: Calendar = .current) -> Date? {
    guard cfg.enabled, let n = currentOrNextNight(cfg, now: now, cal: cal) else { return nil }
    state.manualLockStart = now
    // Pressed again, it never ends sooner. (Later than a day from now, it is from before the Mac's clock was put right.)
    if let e = state.manualLockEnd, e > n.end, e.timeIntervalSince(now) < 26 * 3600 {} else { state.manualLockEnd = n.end }
    state.unlockUntil = nil
    if case .locked(let until) = phase(cfg, state, now: now, cal: cal) { return until }
    return nil
}

public func earlyUnlock(_ cfg: Config, _ state: inout State, now: Date) {
    state.unlockUntil = now.addingTimeInterval(TimeInterval(cfg.freeMinutes * 60))
}

// MARK: - Storage

public struct Store {
    public let dir: URL
    public init(dir: URL? = nil) {
        self.dir = dir ?? dataFolder(home: FileManager.default.homeDirectoryForCurrentUser, env: ProcessInfo.processInfo.environment)
    }
    var configURL: URL { dir.appendingPathComponent("config.json") }
    var stateURL: URL { dir.appendingPathComponent("state.json") }
    public var eventsURL: URL { dir.appendingPathComponent("events.ndjson") }
    public var lockURL: URL { dir.appendingPathComponent(".lock") }

    static let enc: JSONEncoder = { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; e.dateEncodingStrategy = .iso8601; return e }()
    static let dec: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()

    public func loadConfig() -> Config {
        guard let d = try? Data(contentsOf: configURL), let c = try? Store.dec.decode(Config.self, from: d) else { return Config() }
        return c
    }
    public func loadState() -> State {
        guard let d = try? Data(contentsOf: stateURL), let s = try? Store.dec.decode(State.self, from: d) else { return State() }
        return s
    }
    public func save(_ c: Config) throws { try write(Store.enc.encode(c), configURL) }
    public func save(_ s: State) throws { try write(Store.enc.encode(s), stateURL) }
    func write(_ d: Data, _ u: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try d.write(to: u, options: .atomic)
    }
    public func log(_ event: String, _ extra: [String: String] = [:]) {
        var o = extra; o["event"] = event; o["at"] = ISO8601DateFormatter().string(from: Date())
        guard let d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]) else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let h = try? FileHandle(forWritingTo: eventsURL) { h.seekToEndOfFile(); h.write(d + Data("\n".utf8)); try? h.close() }
        else { try? (d + Data("\n".utf8)).write(to: eventsURL) }
    }
    /// Serialises read-modify-write between the CLI and the app.
    public func withLock<T>(_ body: () throws -> T) rethrows -> T {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let fd = open(lockURL.path, O_CREAT | O_RDWR, 0o600)
        if fd >= 0 { flock(fd, LOCK_EX) }
        defer { if fd >= 0 { flock(fd, LOCK_UN); close(fd) } }
        return try body()
    }
}

// MARK: - Clock (fake time for tests and the stage)

public struct Clock {
    let offset: TimeInterval
    public init(fakeStart: Date? = nil) { offset = fakeStart.map { $0.timeIntervalSinceNow } ?? 0 }
    public func now() -> Date { Date().addingTimeInterval(offset) }
}

// MARK: - Durations

/// A colon only ever means a time of day (06:00). A duration carries its units, so "3 min 18 s" can't be
/// taken for "3 h 18 min". Seconds only in the last 5 minutes; above that it rounds up to whole minutes.
public func durationParts(_ s: TimeInterval, seconds: Bool = true) -> [(value: String, unit: String)] {
    let t = max(0, Int(s.rounded(.up))), minutes = (t + 59) / 60
    if minutes >= 60 { return [("\(minutes / 60)", "h")] + (minutes % 60 > 0 ? [("\(minutes % 60)", "min")] : []) }
    if t < 60 { return [("\(t)", "s")] }
    if t > 300 || !seconds { return [("\(minutes)", "min")] }
    return [("\(t / 60)", "min"), (String(format: "%02d", t % 60), "s")]
}
public func fmtCountdown(_ s: TimeInterval, seconds: Bool = true) -> String {
    durationParts(s, seconds: seconds).map { "\($0.value) \($0.unit)" }.joined(separator: " ")
}
/// The same for VoiceOver: "7 Stunden 42 Minuten".
public func spokenDuration(_ s: TimeInterval) -> String {
    let names = ["h": ("Stunde", "Stunden"), "min": ("Minute", "Minuten"), "s": ("Sekunde", "Sekunden")]
    return durationParts(s).map { p in let n = Int(p.value)!; return "\(n) \(n == 1 ? names[p.unit]!.0 : names[p.unit]!.1)" }.joined(separator: " ")
}

/// The night that runs now: when it began (also by "Jetzt sperren") and when it ends. Unlike the phase it doesn't
/// end when the screen is free early: the ring and "Nachtruhe bis 06:00" show the night, not the lock.
public func runningNight(_ cfg: Config, _ state: State, now: Date, cal: Calendar = .current) -> (start: Date, end: Date)? {
    guard cfg.enabled, let n = currentOrNextNight(cfg, now: now, cal: cal) else { return nil }
    let start = min(lockStart(cfg, state, n), manualStart(state, n, cal) ?? .distantFuture)
    return now >= start ? (start, n.end) : nil
}
