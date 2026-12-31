import Foundation

let store = Store()
var args = Array(CommandLine.arguments.dropFirst())

// Chrome starts us as native messaging host with the extension's origin as first argument.
if let first = args.first, first.hasPrefix("chrome-extension://") {
    let input = FileHandle.standardInput, output = FileHandle.standardOutput
    while let req = readNativeMessage(input) {
        writeNativeMessage(handleHostMessage(req, store: store, now: Date()), output)
    }
    exit(0)
}

let aliases = ["youtube": "youtubeMinutes", "linkedin": "linkedinMinutes", "linkedin-beitraege": "linkedinPosts", "linkedin-beiträge": "linkedinPosts", "bildschirm-frei": "screenEnd"]
let json = args.contains("--json"); args.removeAll { $0 == "--json" }
let cmd = args.first ?? "status"
let rest = Array(args.dropFirst())

let df: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
let ddf: DateFormatter = { let f = DateFormatter(); f.dateFormat = "dd.MM., HH:mm"; return f }()
let iso = ISO8601DateFormatter()

func out(_ text: String, _ obj: [String: Any]) {
    if json, let d = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]) { print(String(decoding: d, as: UTF8.self)) }
    else { print(text) }
}
func refuse(_ reason: String, _ code: String = "locked_by_design") -> Never {
    out(reason, ["ok": false, "error": code, "message": reason]); exit(3)
}
func unsaved(_ e: Error) -> Never { let m = "Nicht gespeichert: \(e.localizedDescription)"; out(m, ["ok": false, "error": "not_saved", "message": m]); exit(1) }
func fail(_ reason: String) -> Never { out(reason, ["ok": false, "error": "usage", "message": reason]); exit(2) }

func phaseInfo(_ c: Config, _ s: State, _ now: Date) -> (String, [String: Any]) {
    switch phase(c, s, now: now) {
    case .off: return ("aus", ["phase": "off"])
    case .free(let at, let warn):
        let left = at.timeIntervalSince(now)
        if let night = runningNight(c, s, now: now) { // the screen is free early, the night still runs
            return ("Bildschirm frei · Nachtruhe bis \(df.string(from: night.end)) · nächste Sperre um \(df.string(from: at))",
                    ["phase": "free", "night_until": iso.string(from: night.end), "lock_at": iso.string(from: at), "seconds_left": Int(left)])
        }
        let t = warn ? "frei · Nachtruhe in \(fmtCountdown(left))" : "frei · Nachtruhe um \(df.string(from: at))"
        return (t, ["phase": warn ? "warning" : "free", "lock_at": iso.string(from: at), "seconds_left": Int(left)])
    case .unlocked(let relock, let end):
        return ("vorzeitig entsperrt · wieder gesperrt in \(fmtCountdown(relock.timeIntervalSince(now)))", ["phase": "unlocked", "relock_at": iso.string(from: relock), "end": iso.string(from: end)])
    case .locked(let until):
        return ("gesperrt bis \(df.string(from: until))", ["phase": "locked", "until": iso.string(from: until)])
    }
}

func load() -> (Config, State) {
    store.withLock {
        var c = store.loadConfig(); let s = store.loadState()
        if applyDuePending(&c, state: s, now: Date()) { try? store.save(c); store.log("pending_applied") }
        return (c, s)
    }
}

func dayString(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: d) }
func mins(_ ms: Int) -> Int { ms / 60000 }
func browserLine(_ b: BrowserState, _ now: Date) -> String {
    guard let last = b.lastSync else { return "Erweiterung noch nie verbunden" }
    let ago = Int(now.timeIntervalSince(last))
    let when = ago < 90 ? "gerade eben" : ago < 7200 ? "vor \(ago / 60) Minuten" : "zuletzt \(ddf.string(from: last))"
    return "Erweiterung verbunden (\(when))" + (b.problems.isEmpty ? "" : " · \(b.problems.count) Problem(e) mit Seiten-Umbau")
}
/// Is a program with this end of its path running? Asked of the kernel: starting pgrep took ten times as long as all the rest.
func running(_ path: String) -> Bool {
    var pids = [pid_t](repeating: 0, count: max(0, Int(proc_listallpids(nil, 0))) + 64)
    let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    return pids.prefix(max(0, Int(n))).contains { proc_pidpath($0, &buffer, UInt32(buffer.count)) > 0 && String(cString: buffer).hasSuffix(path) }
}
func chromeRunning() -> Bool { running("/Google Chrome") }
func agentRunning() -> Bool { running("/Momban.app/Contents/MacOS/Momban") }

switch cmd {
case "status":
    let (c, s) = load(); let now = Date()
    let (line, obj) = phaseInfo(c, s, now)
    let app = agentRunning()
    var o = obj; o["ok"] = true; o["nachtruhe"] = "\(c.start)-\(c.end)"; o["agent_running"] = app
    o["pending"] = c.pending.map { ["field": $0.field, "value": $0.value, "effective_at": iso.string(from: $0.effectiveAt)] }
    var text = "jetzt       \(line)\nnachtruhe   \(c.start)–\(c.end)\(c.enabled ? "" : " (aus)")" + (c.screenEnd.map { "\nbildschirm  gesperrt \(c.start)–\($0), danach frei (Nachtläufe der Agents); LinkedIn-Feed und YouTube bleiben bis \(c.end) zu" } ?? "") + "\nentsperren  \(c.words) Wörter tippen, dann \(c.freeMinutes) Minuten frei\nerinnerung  \(c.warnMinutes) Minuten vorher, +\(c.extendMinutes) Minuten einmal pro Abend"
    let b = store.loadBrowser(); let today = dayString(now)
    let ytUsed = b.day == today ? b.youtubeUsedMs : 0, liUsed = b.day == today ? b.linkedinUsedMs : 0, liPosts = b.day == today ? b.linkedinPosts : 0
    let night = browserNight(c, s, now: now) != nil
    if let yt = c.youtubeMinutes {
        text += "\nyoutube     " + (night ? "zu (Nachtruhe)" : "\(mins(ytUsed)) von \(yt) Minuten heute")
    }
    if let lm = c.linkedinMinutes, let lp = c.linkedinPosts {
        text += "\nlinkedin    " + (night ? "zu (Nachtruhe)" : "Feed: \(mins(liUsed)) von \(lm) Minuten, \(liPosts) von \(lp) Beiträgen heute" + (b.linkedinPaused ? ", selbst gesperrt" : ""))
    }
    text += "\nchrome      " + browserLine(b, now)
    o["browser"] = ["connected": b.lastSync != nil, "last_sync": b.lastSync.map { iso.string(from: $0) } as Any, "night_block": night,
                    "youtube": ["used_minutes": ytUsed / 60000, "limit_minutes": c.youtubeMinutes as Any],
                    "linkedin": ["used_minutes": liUsed / 60000, "posts": liPosts, "limit_minutes": c.linkedinMinutes as Any, "limit_posts": c.linkedinPosts as Any, "paused": b.linkedinPaused],
                    "problems": b.problems]
    let names = Dictionary(aliases.map { ($0.value, $0.key) }, uniquingKeysWith: { a, b in min(a, b) })
    for p in c.pending { text += "\nwartet      \(names[p.field] ?? p.field) → \(p.value) ab \(ddf.string(from: p.effectiveAt))" }
    let problems = store.problems(); o["problems"] = problems
    for p in problems { text += "\nachtung     " + p }
    if !app { text += "\nhinweis     Die Momban-App läuft nicht. `momban doctor` hilft." }
    out(text, o)

case "config":
    let (c, _) = load()
    let d = (try? { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; e.dateEncodingStrategy = .iso8601; return try e.encode(c) }()) ?? Data()
    print(String(decoding: d, as: UTF8.self))

case "set":
    guard rest.count == 2 else { fail("Aufruf: momban set nachtruhe 21:45-06:00 | momban set <einstellung> <wert>\nEinstellungen: \(settableFields.joined(separator: ", "))") }
    var changes: [(String, String)] = []
    if rest[0] == "nachtruhe" {
        let p = rest[1].split(separator: "-").map(String.init)
        guard p.count == 2 else { fail("Format: 21:45-06:00") }
        changes = [("start", p[0]), ("end", p[1])]
    } else { changes = [(aliases[rest[0]] ?? rest[0], rest[1])] }
    var lines: [String] = []; var results: [[String: Any]] = []; var bad: String? = nil
    store.withLock {
        var c = store.loadConfig(); let now = Date()
        for (f, v) in changes {
            let r = requestChange(&c, field: f, value: v, now: now)
            switch r {
            case .applied: lines.append("\(f) → \(v): gilt sofort."); results.append(["field": f, "value": v, "result": "applied"])
            case .unchanged: lines.append("\(f) ist schon \(v)."); results.append(["field": f, "value": v, "result": "unchanged"])
            case .pending(let at): lines.append("\(f) → \(v): Lockern wirkt erst nach 24 Stunden (ab \(ddf.string(from: at)))."); results.append(["field": f, "value": v, "result": "pending", "effective_at": iso.string(from: at)])
            case .invalid(let m): bad = m
            }
        }
        if bad == nil { do { try store.save(c) } catch { unsaved(error) }; store.log("set", Dictionary(uniqueKeysWithValues: changes)) }
    }
    if let b = bad { fail(b) }
    if changes.count > 1 { let real = lines.filter { !$0.contains(" ist schon ") }; lines = real.isEmpty ? ["Nachtruhe ist schon \(rest[1])."] : real }
    out(lines.joined(separator: "\n"), ["ok": true, "changes": results])

case "extend":
    var res: ExtendResult = .used; var c = Config()
    store.withLock {
        c = store.loadConfig(); var s = store.loadState()
        res = extend(c, &s, now: Date())
        if case .ok = res { do { try store.save(s) } catch { unsaved(error) }; store.log("extend") }
    }
    switch res {
    case .ok(let at): out("+\(c.extendMinutes) Minuten. Nachtruhe jetzt um \(df.string(from: at)).", ["ok": true, "lock_at": iso.string(from: at)])
    case .used: refuse("Die \(c.extendMinutes) Minuten sind heute schon genutzt.")
    case .notNow(let m): refuse(m)
    }

case "lock":
    var until: Date? = nil
    store.withLock {
        let c = store.loadConfig(); var s = store.loadState()
        until = lockNow(c, &s, now: Date())
        if until != nil { do { try store.save(s) } catch { unsaved(error) }; store.log("lock_now") }
    }
    guard let u = until else {
        let c = store.loadConfig()
        refuse(c.enabled ? "Der Bildschirm ist ab \(c.screenEnd ?? c.end) für die Agents frei; die nächste Sperre kommt um \(c.start)." : "Momban ist aus.", c.enabled ? "screen_free" : "off")
    }
    out("Gesperrt bis \(df.string(from: u)).", ["ok": true, "until": iso.string(from: u)])

case "unlock":
    refuse("Entsperren geht nur am Sperrbildschirm, durch Tippen. Auch Agents können das nicht.")

case "log":
    guard let n = Int(rest.first ?? "20"), n >= 0 else { fail("Aufruf: momban log [n], zum Beispiel momban log 20") }
    let lines = ((try? String(contentsOf: store.eventsURL, encoding: .utf8)) ?? "").split(separator: "\n").suffix(n)
    print(lines.joined(separator: "\n"))

case "doctor":
    var issues = store.problems()
    if !issues.isEmpty { issues.append("Beim nächsten Speichern (zum Beispiel momban set words \(store.loadConfig().words)) schreibt Momban die Datei neu; die beschädigte bleibt in \(store.dir.path) daneben liegen.") }
    if !agentRunning() { issues.append("Die Momban-App läuft nicht. Starten: launchctl kickstart gui/\(getuid())/org.momban.agent") }
    let plist = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/org.momban.agent.plist")
    if !FileManager.default.fileExists(atPath: plist.path) { issues.append("LaunchAgent fehlt: scripts/install.sh ausführen.") }
    if let old = oldInstallation(home: FileManager.default.homeDirectoryForCurrentUser) { issues.append(old) }
    let nmh = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts/\(hostName).json")
    if !FileManager.default.fileExists(atPath: nmh.path) { issues.append("Chrome-Anbindung fehlt: scripts/install.sh ausführen.") }
    if browserSilent(store.loadBrowser(), chromeRunning: chromeRunning(), now: Date()) { issues.append("Chrome läuft, aber die Momban-Erweiterung meldet sich nicht (entfernt oder ausgeschaltet?). chrome://extensions prüfen.") }
    if FileManager.default.fileExists(atPath: "/Applications/Cold Turkey Blocker.app") { issues.append("Cold Turkey ist installiert. Prüfen, dass dort kein Abend-Block läuft, sonst sperren zwei Programme.") }
    out(issues.isEmpty ? "Alles in Ordnung." : issues.map { "· " + $0 }.joined(separator: "\n"), ["ok": issues.isEmpty, "issues": issues])
    exit(issues.isEmpty ? 0 : 1)

case "help", "-h", "--help":
    print("""
    Momban: Nachtruhe für den Mac

      momban status [--json]               Was gerade gilt
      momban set nachtruhe 21:45-06:00     Zeiten ändern (früher: sofort, später: nach 24 h)
      momban set <einstellung> <wert>      \(settableFields.joined(separator: ", "))
      momban set youtube 45                YouTube-Minuten pro Tag (weniger: sofort, mehr: nach 24 h)
      momban set linkedin 15               LinkedIn-Feed-Minuten pro Tag
      momban set linkedin-beitraege 15     LinkedIn-Feed-Beiträge pro Tag
      momban set bildschirm-frei 23:30     Bildschirm ab dann frei (Agents), Browser bleibt bis Ende zu
      momban extend                        +5 Minuten, einmal pro Abend, in den letzten 5 Minuten
      momban lock                          Jetzt sperren (bis Ende der Nachtruhe)
      momban log [n]                       Letzte Ereignisse
      momban doctor                        Prüft die Installation
      momban config                        Alle Werte als JSON

    Abgelehnte Änderungen enden mit Exit-Code 3.
    """)
default:
    fail("Unbekannter Befehl: \(cmd). `momban help` zeigt alle.")
}
