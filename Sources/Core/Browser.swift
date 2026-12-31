import Foundation

// The Chrome extension (extension/) talks to Momban through Chrome's native messaging: Chrome starts
// the `momban` binary with the extension's origin as first argument and exchanges length-prefixed JSON
// on stdin/stdout. Momban owns the limits (one ratchet for everything); the extension counts usage,
// enforces the limits in the page and blocks YouTube and LinkedIn during the Nachtruhe.

public let hostName = "org.momban.host"

/// What the extension last reported. Written by the host, read by `momban status` and the app.
public struct BrowserState: Codable, Equatable {
    public var lastSync: Date? = nil
    public var version: String? = nil
    public var day: String? = nil
    public var youtubeUsedMs: Int = 0
    public var linkedinUsedMs: Int = 0
    public var linkedinPosts: Int = 0
    public var linkedinPaused: Bool = false
    public var problems: [String] = []
    public init() {}
}

/// Field names on the extension's side (its `settings`) and in Momban's config.
public let browserFields: [(ext: String, cfg: String)] = [
    ("ytMaxMinutes", "youtubeMinutes"),
    ("maxMinutes", "linkedinMinutes"),
    ("maxPosts", "linkedinPosts"),
]

extension Store {
    var browserURL: URL { dir.appendingPathComponent("browser.json") }
    /// Field by field like the settings, but without a copy: the extension counts by itself and says it again within
    /// 30 seconds, and the larger number wins. Only what the user loses with both would be gone.
    public func loadBrowser() -> BrowserState {
        var b = BrowserState(), f = Fields(browserURL)
        b.lastSync = f.read("lastSync", Fields.date)
        b.version = f.read("version", Fields.string)
        b.day = f.read("day", Fields.string)
        b.youtubeUsedMs = max(0, f.read("youtubeUsedMs", Fields.int) ?? 0)
        b.linkedinUsedMs = max(0, f.read("linkedinUsedMs", Fields.int) ?? 0)
        b.linkedinPosts = max(0, f.read("linkedinPosts", Fields.int) ?? 0)
        b.linkedinPaused = f.read("linkedinPaused", Fields.bool) ?? false
        b.problems = f.read("problems") { ($0 as? [Any])?.compactMap { $0 as? String } } ?? []
        return b
    }
    public func save(_ b: BrowserState) throws { try write(Store.enc.encode(b), browserURL, copy: false) }
}

/// The night as the browser sees it: blocked while the screen lock runs and in the free time after an
/// early unlock, i.e. from the lock until the end of the Nachtruhe.
public func browserNight(_ cfg: Config, _ state: State, now: Date, cal: Calendar = .current) -> Date? {
    var full = cfg; full.screenEnd = nil // the browser stays closed until the Nachtruhe ends
    switch phase(full, state, now: now, cal: cal) {
    case .locked(let until): return until
    case .unlocked(_, let end): return end
    default: return nil
    }
}

/// Never trust a number: an Int made from 1e300 would stop the program.
func int(_ v: Any?) -> Int? {
    if let i = v as? Int { return i }
    if let d = v as? Double { return Int(exactly: d.rounded(.towardZero)) }
    if let s = v as? String { return Int(s) }
    return nil
}

/// One request from the extension → one reply. `now` is injectable for tests.
public func handleHostMessage(_ req: [String: Any], store: Store, now: Date, cal: Calendar = .current) -> [String: Any] {
    let iso = ISO8601DateFormatter()
    let type = req["type"] as? String ?? "sync"
    var reply: [String: Any] = ["ok": true, "type": type]
    var setResult: [String: Any]? = nil
    var usage: [String: Any]? = nil

    let (cfg, state) = store.withLock { () -> (Config, State) in
        var c = store.loadConfig(); let s = store.loadState()
        var changed = applyDuePending(&c, state: s, now: now, cal: cal), adopted: [String: String] = [:]

        if type == "sync" {
            // First contact: adopt the extension's own limits, so nothing gets looser by connecting.
            let local = req["limits"] as? [String: Any] ?? [:]
            for f in browserFields where c.get(f.cfg) == "" {
                if let v = int(local[f.ext]), let limit = valid(f.cfg, String(min(v, 1440))) { c.setRaw(f.cfg, limit); adopted[f.cfg] = limit }
            }
            if !adopted.isEmpty { changed = true }

            var b = store.loadBrowser()
            let first = b.lastSync == nil
            b.lastSync = now
            b.version = req["version"] as? String
            let day = req["day"] as? String
            let yt = req["youtube"] as? [String: Any] ?? [:]
            let li = req["linkedin"] as? [String: Any] ?? [:]
            let (ytMs, liMs, liPosts) = (max(0, int(yt["usedMs"]) ?? 0), max(0, int(li["usedMs"]) ?? 0), max(0, int(li["posts"]) ?? 0))
            // Usage only grows during a day: if the extension's storage was reset (reinstalled, new id),
            // Momban still knows what was used and gives it back below.
            if day == nil {
                // no usage in this message (e.g. a bare status ping): keep what we have
            } else if b.day == day {
                b.youtubeUsedMs = max(b.youtubeUsedMs, ytMs)
                b.linkedinUsedMs = max(b.linkedinUsedMs, liMs)
                b.linkedinPosts = max(b.linkedinPosts, liPosts)
            } else {
                (b.youtubeUsedMs, b.linkedinUsedMs, b.linkedinPosts) = (ytMs, liMs, liPosts)
            }
            if day != nil { b.day = day }
            b.linkedinPaused = li["paused"] as? Bool ?? false
            usage = ["day": b.day ?? "", "youtubeUsedMs": b.youtubeUsedMs, "linkedinUsedMs": b.linkedinUsedMs, "linkedinPosts": b.linkedinPosts]
            b.problems = req["problems"] as? [String] ?? []
            if (try? store.save(b)) != nil, first { store.log("browser_connected", ["version": b.version ?? "?"]) }
        } else if type == "set" {
            let extField = req["field"] as? String ?? ""
            let value = int(req["value"]).map(String.init) ?? ""
            if let f = browserFields.first(where: { $0.ext == extField || $0.cfg == extField }) {
                let before = c, r = requestChange(&c, field: f.cfg, value: value, now: now)
                switch r {
                case .applied: setResult = ["result": "applied"]
                case .unchanged: setResult = ["result": "unchanged"]
                case .pending(let at): setResult = ["result": "pending", "effective_at": iso.string(from: at)]
                case .invalid(let m): setResult = ["result": "invalid", "message": m]
                }
                if c != before {
                    do { try store.save(c); changed = false; if r != .unchanged { store.log("set", [f.cfg: value, "via": "chrome"]) } }
                    catch { c = before; setResult = ["result": "error", "message": "Nicht gespeichert: \(error.localizedDescription)"] }
                }
            } else {
                setResult = ["result": "invalid", "message": "Unbekannte Einstellung: \(extField)"]
            }
        }
        if changed, (try? store.save(c)) != nil, !adopted.isEmpty { store.log("browser_limits_adopted", adopted) }
        return (c, s)
    }

    var limits: [String: Any] = [:]
    for f in browserFields { if let v = Int(cfg.get(f.cfg) ?? "") { limits[f.ext] = v } }
    reply["limits"] = limits
    reply["pending"] = cfg.pending.compactMap { p -> [String: Any]? in
        guard let f = browserFields.first(where: { $0.cfg == p.field }) else { return nil }
        return ["field": f.ext, "value": Int(p.value) ?? 0, "effective_at": iso.string(from: p.effectiveAt)]
    }
    if let until = browserNight(cfg, state, now: now, cal: cal) {
        reply["night"] = ["active": true, "until": iso.string(from: until), "until_hm": hm(until, cal)]
    } else {
        reply["night"] = ["active": false]
    }
    reply["nachtruhe"] = "\(cfg.start)-\(cfg.end)"
    if let s = setResult { reply["set"] = s }
    if let u = usage { reply["usage"] = u }
    return reply
}

func hm(_ d: Date, _ cal: Calendar) -> String {
    let c = cal.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}

// MARK: - Native messaging framing (4-byte little-endian length + UTF-8 JSON)

public func readNativeMessage(_ h: FileHandle) -> [String: Any]? {
    let lenData = h.readData(ofLength: 4)
    guard lenData.count == 4 else { return nil }
    let len = lenData.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))) }
    guard len > 0, len < 1 << 20 else { return nil }
    let body = h.readData(ofLength: len)
    guard body.count == len else { return nil }
    return (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
}

public func writeNativeMessage(_ obj: [String: Any], _ h: FileHandle) {
    guard let body = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]) else { return }
    var len = UInt32(body.count).littleEndian
    h.write(Data(bytes: &len, count: 4) + body)
}

/// Chrome is running but the extension hasn't checked in for a while (removed or turned off?).
public func browserSilent(_ b: BrowserState, chromeRunning: Bool, now: Date, after: TimeInterval = 300) -> Bool {
    guard chromeRunning else { return false }
    guard let last = b.lastSync else { return true }
    return now.timeIntervalSince(last) > after
}
