import AppKit
import SwiftUI

// MARK: - Options

struct Options {
    var testDisplay: CGDirectDisplayID? = nil  // stage only: no kiosk options, windows on this display
    var fakeNow: Date? = nil
    var grace: TimeInterval? = nil             // stage only: seconds after the start in which nothing locks
    static func parse() -> Options {
        var o = Options(); let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--test-display"), i + 1 < a.count { o.testDisplay = UInt32(a[i + 1]); setenv("CURFEW_TEST", "1", 1) }
        if let i = a.firstIndex(of: "--fake-now"), i + 1 < a.count { o.fakeNow = ISO8601DateFormatter().date(from: a[i + 1]) }
        if o.testDisplay != nil, let i = a.firstIndex(of: "--grace"), i + 1 < a.count { o.grace = TimeInterval(a[i + 1]) }
        if let i = a.firstIndex(of: "--data-dir"), i + 1 < a.count { setenv("CURFEW_DIR", a[i + 1], 1) }
        return o
    }
}

let ink = Color(red: 0xED / 255, green: 0xED / 255, blue: 0xED / 255)
let muted = Color(red: 0x8A / 255, green: 0x8A / 255, blue: 0x8A / 255)
let dim = Color(red: 0x5A / 255, green: 0x5A / 255, blue: 0x5A / 255)
let track = Color(red: 0x1F / 255, green: 0x1F / 255, blue: 0x1F / 255)
func hg(_ size: CGFloat, _ w: Font.Weight = .regular) -> Font {
    if NSFont(name: "Host Grotesk", size: size) != nil { return .custom("Host Grotesk", size: size).weight(w) }
    return .system(size: size, weight: w)
}
let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()

// MARK: - Model

final class Model: ObservableObject {
    let store = Store()
    let clock: Clock
    @Published var phase: Phase = .off
    @Published var displayPhase: Phase = .off   // what the pill shows (differs during the start-up grace)
    @Published var now = Date()
    @Published var cfg = Config()
    @Published var state = State()
    // typing
    @Published var words: [String] = []
    @Published var index = 0
    @Published var typed = ""
    @Published var shake = 0
    @Published var typingStarted = false
    /// "Wegklicken": hides the pill until the next milestone (10, 5, 1 minute left) of the same countdown.
    var dismissed: (target: Date, until: TimeInterval)? = nil

    func dismissPill(target: Date) {
        let left = target.timeIntervalSince(now)
        let next = [600.0, Double(cfg.extendWindowMinutes * 60), 60].filter { $0 < left - 1 }.max() ?? 0
        dismissed = (target, next)
        store.log("pill_dismissed", ["until_left": String(Int(next))])
    }
    func pillDismissed(target: Date) -> Bool {
        guard let d = dismissed, d.target == target else { return false }
        return target.timeIntervalSince(now) > d.until
    }

    init(clock: Clock) { self.clock = clock }

    func tick() {
        now = clock.now()
        store.withLock {
            var c = store.loadConfig(); let s = store.loadState()
            if applyDuePending(&c, state: s, now: now) { try? store.save(c); store.log("pending_applied") }
            if c != cfg { cfg = c }
            if s != state { state = s }
        }
        let p = Core_phase(cfg, state, now)
        if p != phase {
            if case .locked = p { resetTyping() }
            phase = p
        }
    }
    func resetTyping() {
        words = challengeWords(cfg.words); index = 0; typed = ""; typingStarted = false
        if ProcessInfo.processInfo.environment["CURFEW_TEST"] == "1" { try? words.joined(separator: " ").write(to: store.dir.appendingPathComponent("test-words"), atomically: true, encoding: .utf8) }
    }

    func key(_ chars: String, isBackspace: Bool, isEscape: Bool) {
        guard case .locked = phase, !words.isEmpty else { return }
        if isEscape { typed = ""; return }
        if isBackspace { if !typed.isEmpty { typed.removeLast() }; return }
        for ch in chars {
            guard index < words.count, case .locked = phase else { return }
            typingStarted = true
            let word = words[index]
            if ch == " " || ch == "\r" {
                if typed.lowercased() == word.lowercased() { advance() } else if !typed.isEmpty { shake += 1 }
                continue
            }
            let next = typed + String(ch)
            if word.lowercased().hasPrefix(next.lowercased()) {
                typed = next
                if typed.count == word.count && index == words.count - 1 { advance() }
            } else { shake += 1 }
        }
    }
    private func advance() {
        typed = ""; index += 1
        if index >= words.count {
            store.withLock { var s = store.loadState(); earlyUnlock(cfg, &s, now: clock.now()); try? store.save(s); state = s }
            store.log("early_unlock", ["words": String(words.count)])
            tick()
        }
    }
    func doExtend() {
        store.withLock { var s = store.loadState(); if case .ok = extend(cfg, &s, now: clock.now()) { try? store.save(s); store.log("extend") } }
        tick()
    }
    func doLockNow() {
        store.withLock { var s = store.loadState(); _ = lockNow(cfg, &s, now: clock.now()); try? store.save(s); store.log("lock_now") }
        tick()
    }
    var canExtend: Bool {
        var s = state
        if case .ok = extend(cfg, &s, now: now) { return true }
        return false
    }
}
func Core_phase(_ c: Config, _ s: State, _ n: Date) -> Phase { phase(c, s, now: n) }

// MARK: - Views

struct Ring: View {
    var progress: Double; var size: CGFloat; var line: CGFloat = 1.5; var arc: CGFloat = 3
    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: line)
            Circle().trim(from: 0, to: max(0.001, min(1, progress))).stroke(ink, style: StrokeStyle(lineWidth: arc, lineCap: .round)).rotationEffect(.degrees(-90))
        }.frame(width: size, height: size)
    }
}

/// 24-hour dial: midnight on top, the Nachtruhe as an arc, a dot for now.
struct DayDial: View {
    var start: Int; var end: Int; var now: Date; var size: CGFloat
    var body: some View {
        let s = Double(start) / 1440, e = Double(end) / 1440
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        let n = (Double(c.hour! * 3600 + c.minute! * 60 + c.second!)) / 86400
        let r = size / 2
        let a = n * 2 * .pi - .pi / 2
        ZStack {
            Circle().stroke(track, lineWidth: 1.5)
            if e > s { arc(s, e) } else { arc(s, 1); arc(0, e) }
            Circle().fill(ink).frame(width: 10, height: 10).offset(x: r * cos(a), y: r * sin(a))
            ForEach([0, 6, 12, 18], id: \.self) { h in
                let ha = Double(h) / 24 * 2 * .pi - .pi / 2
                Text(String(format: "%02d", h)).font(hg(10, .medium)).foregroundColor(dim).offset(x: (r - 16) * cos(ha), y: (r - 16) * sin(ha))
            }
        }.frame(width: size, height: size)
    }
    func arc(_ a: Double, _ b: Double) -> some View {
        Circle().trim(from: a, to: b).stroke(ink, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
    }
}

struct PillView: View {
    @ObservedObject var m: Model
    @SwiftUI.State var hoverX = false
    func target() -> Date? {
        switch m.displayPhase { case .free(let a, _): return a; case .unlocked(let r, _): return r; default: return nil }
    }
    var body: some View {
        let (title, sub, left, total) = info()
        HStack(spacing: 14) {
            Ring(progress: 1 - left / total, size: 22, line: 1.5, arc: 2.5)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(hg(15, .regular)).foregroundColor(ink).monospacedDigit()
                Text(sub).font(hg(12)).foregroundColor(muted)
            }
            Spacer(minLength: 8)
            if m.canExtend {
                Button(action: { m.doExtend() }) {
                    Text("+\(m.cfg.extendMinutes) Minuten").font(hg(13)).foregroundColor(ink)
                        .padding(.horizontal, 14).frame(height: 28)
                        .overlay(Capsule().stroke(Color(white: 0.23), lineWidth: 1))
                }.buttonStyle(.plain)
            }
            Button(action: { if let t = target() { m.dismissPill(target: t) } }) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                    .foregroundColor(hoverX ? ink : dim).frame(width: 24, height: 24)
                    .background(Circle().fill(hoverX ? Color(white: 0.14) : Color.clear))
            }.buttonStyle(.plain).onHover { hoverX = $0 }.accessibilityLabel("Ausblenden").help("Bis zur nächsten Erinnerung ausblenden")
        }
        .padding(.leading, 18).padding(.trailing, 12).frame(height: 60)
        .background(Capsule().fill(Color.black))
        .overlay(Capsule().stroke(Color(white: 0.15), lineWidth: 1))
        .padding(10)
    }
    func info() -> (String, String, Double, Double) {
        switch m.displayPhase {
        case .free(let at, _):
            let left = at.timeIntervalSince(m.now)
            let extended = m.state.extendedNight != nil && (currentOrNextNight(m.cfg, now: m.now).map { $0.key == m.state.extendedNight } ?? false)
            let sub = left <= 60 ? "Gleich ist Schluss" : extended ? "Verlängert bis \(hm.string(from: at))" : left <= Double(m.cfg.extendWindowMinutes * 60) ? (m.canExtend ? "Einmal pro Abend verlängerbar" : "Zeit, zum Ende zu kommen") : "Zeit, langsam abzuschließen"
            return ("Nachtruhe in \(fmtCountdown(left))", sub, left, Double(m.cfg.warnMinutes * 60))
        case .unlocked(let r, _):
            let left = r.timeIntervalSince(m.now)
            return ("Wieder gesperrt in \(fmtCountdown(left))", "Vorzeitig entsperrt", left, Double(m.cfg.freeMinutes * 60))
        default: return ("", "", 1, 1)
        }
    }
}

struct LockView: View {
    @ObservedObject var m: Model
    var main: Bool
    var body: some View {
        ZStack {
            Color.black
            if main && m.typingStarted { typing } else { resting }
        }.ignoresSafeArea()
    }
    var until: Date { if case .locked(let u) = m.phase { return u }; return m.now }
    var resting: some View {
        VStack(spacing: 0) {
            Spacer()
            Text("Gute Nacht.").font(hg(64, .light)).foregroundColor(ink)
            Text("Gesperrt bis \(hm.string(from: until))").font(hg(20)).foregroundColor(muted).padding(.top, 14)
            Text("Deine Agents arbeiten weiter.").font(hg(15)).foregroundColor(dim).padding(.top, 8)
            Spacer()
            if main { Text("Zum vorzeitigen Entsperren einfach lostippen").font(hg(13)).foregroundColor(dim).padding(.bottom, 48) }
        }
    }
    var typing: some View {
        let w = m.words.isEmpty ? "" : m.words[min(m.index, m.words.count - 1)]
        let prev = m.index > 0 ? m.words[m.index - 1] : ""
        let next = m.index + 1 < m.words.count ? m.words[m.index + 1] : ""
        return VStack(spacing: 0) {
            Ring(progress: Double(m.index) / Double(max(1, m.words.count)), size: 96).padding(.top, 64)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 48) {
                Text(prev).font(hg(36, .light)).foregroundColor(Color(white: 0.2)).frame(width: 320, alignment: .trailing)
                ZStack(alignment: .leading) {
                    Text(w).font(hg(104, .light)).foregroundColor(Color(white: 0.25))
                    Text(m.typed).font(hg(104, .light)).foregroundColor(ink)
                }.modifier(Shake(n: CGFloat(m.shake))).animation(.linear(duration: 0.3), value: m.shake)
                Text(next).font(hg(36, .light)).foregroundColor(dim).frame(width: 320, alignment: .leading)
            }.lineLimit(1)
            Text("\(m.index) von \(m.words.count) Wörtern").font(hg(13)).foregroundColor(muted).monospacedDigit().padding(.top, 28)
            Spacer()
            Text("Danach \(m.cfg.freeMinutes) Minuten frei · Esc löscht das Wort").font(hg(13)).foregroundColor(dim).padding(.bottom, 48)
        }
    }
}
struct Shake: GeometryEffect {
    var n: CGFloat
    var animatableData: CGFloat { get { n } set { n = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 8 * sin(n * .pi * 4), y: 0)) }
}

struct MenuView: View {
    @ObservedObject var m: Model
    var close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if case .free = m.phase, let a = parseHM(m.cfg.start), let b = parseHM(m.cfg.end) { DayDial(start: a, end: b, now: m.now, size: 200) }
                else { Ring(progress: progress, size: 200) }
                VStack(spacing: 4) {
                    Text(centre).font(hg(36, .light)).foregroundColor(ink).monospacedDigit()
                    Text(caption).font(hg(13)).foregroundColor(muted)
                }
            }.frame(maxWidth: .infinity).padding(.top, 8)
            VStack(alignment: .leading, spacing: 10) {
                row("Nachtruhe", "\(m.cfg.start)–\(m.cfg.end)", true)
                row("Entsperren", "\(m.cfg.words) Wörter", false)
                row("Erinnerung", "\(m.cfg.warnMinutes) Min. vorher", false)
                ForEach(m.cfg.pending, id: \.field) { p in row("Wartet", "\(p.field) → \(p.value)", false) }
            }.padding(.top, 24).padding(.bottom, 20)
            HStack(spacing: 10) {
                if m.canExtend {
                    pill("+\(m.cfg.extendMinutes) Minuten", primary: true) { m.doExtend(); close() }
                }
                if case .free = m.phase {
                    pill("Jetzt sperren", primary: !m.canExtend) { m.doLockNow(); close() }
                }
            }
            Text("Einstellen: curfew set … oder ein Agent").font(hg(11)).foregroundColor(dim).padding(.top, 14)
        }
        .padding(22).frame(width: 300)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(white: 0.15), lineWidth: 1))
        .fixedSize(horizontal: false, vertical: true)
    }
    var progress: Double {
        switch m.phase {
        case .free(let at, _): return 1 - min(1, at.timeIntervalSince(m.now) / 86400)
        case .unlocked(let r, _): return 1 - r.timeIntervalSince(m.now) / Double(m.cfg.freeMinutes * 60)
        default: return 1
        }
    }
    var centre: String {
        switch m.phase {
        case .free(let at, _): return fmtCountdown(at.timeIntervalSince(m.now)).split(separator: ":").count == 3 ? String(fmtCountdown(at.timeIntervalSince(m.now)).dropLast(3)) : fmtCountdown(at.timeIntervalSince(m.now))
        case .unlocked(let r, _): return fmtCountdown(r.timeIntervalSince(m.now))
        case .locked(let u): return hm.string(from: u)
        case .off: return "aus"
        }
    }
    var caption: String {
        switch m.phase {
        case .free: return "bis Nachtruhe"
        case .unlocked: return "bis zur Sperre"
        case .locked: return "gesperrt bis"
        case .off: return "curfew ist aus"
        }
    }
    func row(_ a: String, _ b: String, _ on: Bool) -> some View {
        HStack(spacing: 10) {
            Rectangle().fill(on ? ink : dim).frame(width: 14, height: 3)
            Text(a).font(hg(14)).foregroundColor(ink)
            Spacer()
            Text(b).font(hg(14)).foregroundColor(muted).monospacedDigit()
        }
    }
    func pill(_ t: String, primary: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(hg(14)).foregroundColor(primary ? .black : ink).frame(maxWidth: .infinity).frame(height: 34)
                .background(Capsule().fill(primary ? ink : Color.clear))
                .overlay(Capsule().stroke(primary ? Color.clear : Color(white: 0.23), lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

// MARK: - Windows

/// A non-activating panel takes the keyboard even when macOS refuses to activate a background app.
final class KeyWindow: NSPanel {
    var onKey: ((NSEvent) -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with e: NSEvent) { onKey?(e) }
    override func performKeyEquivalent(with e: NSEvent) -> Bool { true } // swallow ⌘-shortcuts (no paste, no quit)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let opts = Options.parse()
    lazy var model = Model(clock: Clock(fakeStart: opts.fakeNow))
    var status: NSStatusItem!
    var menuPanel: NSPanel?
    var outsideMonitor: Any?
    var pill: NSPanel?
    var dims: [NSWindow] = []
    var shields: [KeyWindow] = []
    var timer: Timer?
    /// After a login or restart, a running night locks only after this grace period, so a broken lock can never trap anyone.
    /// Counted from the start of the app: never `lazy`, or the grace begins with the first lock and delays it.
    let startedAt = Date()
    var graceUntil: Date { startedAt.addingTimeInterval(opts.grace ?? (opts.testDisplay == nil ? 120 : 0)) }

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = ringIcon(0.25)
        status.button?.imagePosition = .imageLeading; status.button?.setAccessibilityLabel("curfew")
        status.button?.target = self; status.button?.action = #selector(togglePopover)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        model.store.log("agent_start", opts.testDisplay != nil ? ["test_display": String(opts.testDisplay!)] : [:])
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(timer!, forMode: .common)
        update()
        if CommandLine.arguments.contains("--show-menu") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.togglePopover() } }
    }

    @objc func togglePopover() {
        if menuPanel?.isVisible == true { closeMenu() } else { openMenu() }
    }

    /// Our own window instead of NSPopover: fixed size, Eclipse frame, always fully on screen,
    /// and placed top right when the menu-bar icon sits behind the notch.
    func openMenu() {
        let host = NSHostingView(rootView: MenuView(m: model, close: { [weak self] in self?.closeMenu() }))
        let size = host.fittingSize
        let p = KeyWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true
        p.level = .popUpMenu; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.becomesKeyOnlyIfNeeded = true; p.hidesOnDeactivate = false
        p.contentView = host
        p.onKey = { [weak self] e in if e.keyCode == 53 { self?.closeMenu() } }
        let btnFrame = status.button?.window?.frame
        let scr = (opts.testDisplay != nil ? screens.first : nil) ?? btnFrame.flatMap { f in NSScreen.screens.first { $0.frame.contains(NSPoint(x: f.midX, y: f.midY)) } } ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = scr.visibleFrame
        var x = vis.maxX - size.width - 10
        if opts.testDisplay == nil, let f = btnFrame, scr.frame.contains(NSPoint(x: f.midX, y: f.midY)) {
            var hidden = false
            if let l = scr.auxiliaryTopLeftArea, let r = scr.auxiliaryTopRightArea { hidden = f.midX > l.maxX + scr.frame.minX && f.midX < r.minX + scr.frame.minX }
            if !hidden { x = f.midX - size.width / 2 }
        }
        x = min(max(x, vis.minX + 10), vis.maxX - size.width - 10)
        p.setFrameOrigin(NSPoint(x: x, y: vis.maxY - size.height - 6))
        p.orderFrontRegardless()
        if opts.testDisplay == nil { p.makeKey() }
        menuPanel = p
        model.store.log("menu_open", ["frame": NSStringFromRect(p.frame), "screen": NSStringFromRect(scr.frame)])
        if opts.testDisplay == nil { outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.closeMenu() } }
    }
    func closeMenu() {
        if menuPanel != nil { model.store.log("menu_close") }
        menuPanel?.orderOut(nil); menuPanel = nil
        if let m = outsideMonitor { NSEvent.removeMonitor(m); outsideMonitor = nil }
    }
    /// macOS also sends this when the lock itself hides the dock and menu bar. Rebuild only when a
    /// display came, went or changed size, or the lock tears itself down and up forever (flicker).
    @objc func screensChanged() {
        guard screenLayout() != builtFor else { return }
        tearDownShields(); tearDownDims(); update()
    }
    var builtFor: [String] = []
    func screenLayout() -> [String] {
        screens.map { "\(($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0) \(NSStringFromRect($0.frame))" }.sorted()
    }

    var screens: [NSScreen] {
        if let id = opts.testDisplay { return NSScreen.screens.filter { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == id } }
        // Agents' hidden test display (backstage's CGVirtualDisplay "Backstage") stays free at night.
        let real = NSScreen.screens.filter { $0.localizedName != "Backstage" }
        return real.isEmpty ? NSScreen.screens : real
    }

    func update() {
        model.tick()
        var p = model.phase
        if case .locked = p, Date() < graceUntil { p = .free(lockAt: model.now.addingTimeInterval(graceUntil.timeIntervalSinceNow), warn: true) }
        model.displayPhase = p
        // menu bar
        var title = ""
        switch p {
        case .free(let at, let warn): if warn { title = " " + fmtCountdown(at.timeIntervalSince(model.now)) }
        case .unlocked(let r, let end): if r < end { title = " " + fmtCountdown(r.timeIntervalSince(model.now)) }
        default: break
        }
        if status.button?.title != title { status.button?.title = title }
        // pill
        var showPill = false
        if case .free(_, true) = p { showPill = true }
        if case .unlocked(let r, let end) = p, r < end, r.timeIntervalSince(model.now) <= Double(model.cfg.freeMinutes * 60) { showPill = true }
        if showPill, let t: Date = ({ if case .free(let a, _) = p { return a }; if case .unlocked(let r, _) = p { return r }; return nil })(), model.pillDismissed(target: t) { showPill = false }
        if menuPanel?.isVisible == true { showPill = false }
        showPill ? showPillPanel() : hidePill()
        // dim
        var dimAlpha: CGFloat = 0
        let lockAt: Date? = { if case .free(let a, true) = p { return a }; if case .unlocked(let r, let e) = p, r < e { return r }; return nil }()
        if let a = lockAt { let left = a.timeIntervalSince(model.now); let d = Double(max(1, model.cfg.dimSeconds)); if left < d { dimAlpha = CGFloat(0.65 * (1 - left / d)) } }
        setDim(dimAlpha)
        // shield
        if case .locked = p { showShields() } else { tearDownShields() }
    }

    // pill
    func showPillPanel() {
        guard let scr = screens.first else { return }
        if pill == nil {
            let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.level = .statusBar; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.hidesOnDeactivate = false; p.isMovable = false
            let v = NSHostingView(rootView: PillView(m: model)); p.contentView = v
            pill = p
        }
        let size = NSSize(width: model.canExtend ? 450 : 360, height: 80)
        let f = scr.visibleFrame
        let frame = NSRect(x: f.maxX - size.width - 8, y: f.maxY - size.height - 4, width: size.width, height: size.height)
        if pill!.frame != frame { pill!.setFrame(frame, display: true) }
        if !pill!.isVisible { pill!.orderFrontRegardless(); model.store.log("pill_shown") }
    }
    func hidePill() { pill?.orderOut(nil) }

    // dim
    func setDim(_ a: CGFloat) {
        if a <= 0.001 { tearDownDims(); return }
        if dims.isEmpty {
            builtFor = screenLayout()
            for s in screens {
                let w = NSWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
                w.backgroundColor = .black; w.isOpaque = false; w.ignoresMouseEvents = true
                w.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1)
                w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                w.setFrame(s.frame, display: false); w.orderFrontRegardless(); dims.append(w)
            }
        }
        for w in dims { w.alphaValue = a }
    }
    func tearDownDims() { dims.forEach { $0.orderOut(nil) }; dims = [] }

    // shield
    func showShields() {
        if shields.isEmpty {
            model.store.log("shield_up")
            builtFor = screenLayout()
            let kiosk = opts.testDisplay == nil
            for (i, s) in screens.enumerated() {
                let w = KeyWindow(contentRect: s.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                w.becomesKeyOnlyIfNeeded = false; w.hidesOnDeactivate = false
                w.backgroundColor = .black; w.isOpaque = true
                w.level = kiosk ? NSWindow.Level(rawValue: Int(CGShieldingWindowLevel())) : .statusBar
                w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                w.contentView = NSHostingView(rootView: LockView(m: model, main: i == 0))
                w.setFrame(s.frame, display: true)
                w.onKey = { [weak self] e in
                    guard let self else { return }
                    self.model.key(e.characters ?? "", isBackspace: e.keyCode == 51, isEscape: e.keyCode == 53)
                }
                shields.append(w)
            }
            tearDownDims(); hidePill(); closeMenu()
        }
        if opts.testDisplay == nil {
            if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
            let want: NSApplication.PresentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit, .disableSessionTermination, .disableHideApplication, .disableAppleMenu]
            if NSApp.presentationOptions != want { NSApp.presentationOptions = want }
        }
        for w in shields { if !w.isVisible { w.orderFrontRegardless() } }
        if opts.testDisplay == nil, let first = shields.first, !first.isKeyWindow { first.makeKeyAndOrderFront(nil) }
        // Stage tests type through a file, so they never take the user's keyboard focus.
        if opts.testDisplay != nil {
            let f = model.store.dir.appendingPathComponent("test-keys")
            if let keys = try? String(contentsOf: f, encoding: .utf8) {
                try? FileManager.default.removeItem(at: f)
                model.key(keys, isBackspace: false, isEscape: false)
            }
        }
    }
    func tearDownShields() {
        guard !shields.isEmpty else { return }
        shields.forEach { $0.orderOut(nil) }; shields = []
        if opts.testDisplay == nil { NSApp.presentationOptions = [] }
        model.store.log("shield_down")
    }

    func ringIcon(_ part: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { r in
            let c = NSPoint(x: 8, y: 8)
            let p = NSBezierPath(); p.appendArc(withCenter: c, radius: 6.25, startAngle: 0, endAngle: 360); p.lineWidth = 1.5
            NSColor.black.withAlphaComponent(0.35).setStroke(); p.stroke()
            let a = NSBezierPath(); a.appendArc(withCenter: c, radius: 6.25, startAngle: 90, endAngle: 90 - 360 * part, clockwise: true)
            a.lineWidth = 1.5; a.lineCapStyle = .round; NSColor.black.setStroke(); a.stroke()
            return true
        }
        img.isTemplate = true
        return img
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
