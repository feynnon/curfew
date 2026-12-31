import AppKit
import SwiftUI

// MARK: - Options

struct Options {
    var testDisplay: CGDirectDisplayID? = nil  // stage only: no kiosk options, windows on this display
    var fakeNow: Date? = nil
    var likeLive = false                       // stage only: leave the dusk out of screenshots, as in real life
    var grace: TimeInterval? = nil             // stage only: seconds after the start in which nothing locks
    static func parse() -> Options {
        var o = Options(); let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--test-display"), i + 1 < a.count { o.testDisplay = UInt32(a[i + 1]); setenv("MOMBAN_TEST", "1", 1) }
        if let i = a.firstIndex(of: "--fake-now"), i + 1 < a.count { o.fakeNow = ISO8601DateFormatter().date(from: a[i + 1]) }
        if o.testDisplay != nil, let i = a.firstIndex(of: "--grace"), i + 1 < a.count { o.grace = TimeInterval(a[i + 1]) }
        if o.testDisplay != nil, a.contains("--reduce-motion") { stillForTest = true }
        if o.testDisplay != nil, a.contains("--more-contrast") { contrastForTest = true }
        o.likeLive = a.contains("--no-capture")
        if let i = a.firstIndex(of: "--data-dir"), i + 1 < a.count { setenv("MOMBAN_DIR", a[i + 1], 1) }
        return o
    }
}

let hm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()
let dayTime: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "de"); f.dateFormat = "EEEEEE HH:mm"; return f }()

// MARK: - Model

final class Model: ObservableObject {
    let store = Store()
    let clock: Clock
    var copied = false                          // the files have their copy, see Store.keepCopies
    @Published var phase: Phase = .off
    @Published var displayPhase: Phase = .off   // what the pill shows (differs during the start-up grace)
    var grace = false                           // just started during a night: the lock waits a moment
    @Published var now = Date()
    @Published var cfg = Config()
    @Published var state = State()
    // typing
    @Published var words: [String] = []
    @Published var index = 0
    @Published var typed = ""
    @Published var shake = 0
    @Published var wrong = false
    @Published var typingStarted = false
    let door = DoorMotion()
    /// "Wegklicken": hides the pill until the next milestone (10, 5, 1 minute left) of the same countdown.
    var dismissed: (target: Date, until: TimeInterval)? = nil

    func dismissPill(target: Date) {
        let left = target.timeIntervalSince(now)
        let next = grace ? 0 : [600.0, Double(cfg.extendWindowMinutes * 60), 60].filter { $0 < left - 1 }.max() ?? 0
        dismissed = (target, next)
        store.log("pill_dismissed", ["until_left": String(Int(next))])
    }
    func pillDismissed(target: Date) -> Bool {
        guard let d = dismissed, abs(d.target.timeIntervalSince(target)) < 2 else { return false }
        return target.timeIntervalSince(now) > d.until
    }

    init(clock: Clock) { self.clock = clock }

    func tick() {
        now = clock.now()
        store.withLock {
            var c = store.loadConfig(); let s = store.loadState()
            if applyDuePending(&c, state: s, now: now) { try? store.save(c); store.log("pending_applied") }
            if c != cfg || s != state || !copied { store.keepCopies(); copied = true }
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
        words = challengeWords(cfg.words); index = 0; typed = ""; typingStarted = false; door.reset()
        if ProcessInfo.processInfo.environment["MOMBAN_TEST"] == "1" { try? words.joined(separator: " ").write(to: store.dir.appendingPathComponent("test-words"), atomically: true, encoding: .utf8) }
    }

    func key(_ chars: String, isBackspace: Bool, isEscape: Bool) {
        guard case .locked = phase, !words.isEmpty else { return }
        if isEscape { typed = ""; return }
        if isBackspace { if !typed.isEmpty { typed.removeLast() }; return }
        for ch in chars {
            guard index < words.count, case .locked = phase else { return }
            if !typingStarted { typingStarted = true; door.wakeUp() }
            switch stroke(ch, typed: typed, word: words[index]) {
            case .letter(let t): typed = t; door.letter()
            case .finished: advance()
            case .wrong: miss()
            case .nothing: break
            }
        }
    }
    private func miss() {
        shake += 1; wrong = true; door.pushBack(); let n = shake
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.shake) { if self.shake == n { self.wrong = false } }
    }
    private func advance() {
        typed = ""; index += 1; door.word(index, of: words.count)
        if index < words.count { announce(spokenWord) }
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

// MARK: - Windows

/// A non-activating panel takes the keyboard even when macOS refuses to activate a background app.
final class KeyWindow: NSPanel {
    var onKey: ((NSEvent) -> Bool)?  // true = done with it
    /// Off on the stage. macOS hands the keyboard to such a panel by itself, while the user's app still counts as in front:
    /// on 30 Dec 2026 the test lock swallowed the user's typing for 5 seconds per picture.
    static var takesKeys = true
    override var canBecomeKey: Bool { Self.takesKeys }
    override var canBecomeMain: Bool { Self.takesKeys }
    override func keyDown(with e: NSEvent) { if onKey?(e) != true { super.keyDown(with: e) } }
    override func performKeyEquivalent(with e: NSEvent) -> Bool { true } // swallow ⌘-shortcuts (no paste, no quit)
}

/// Second line of defence for the pointer: hiding it needs the app in front, a cursor area doesn't.
final class PointerlessView: NSHostingView<LockView> {
    static let none = NSCursor(image: NSImage(size: NSSize(width: 1, height: 1), flipped: false) { _ in true }, hotSpot: .zero)
    override func resetCursorRects() { addCursorRect(bounds, cursor: Self.none) }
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
    var shieldsSince = Date.distantPast
    var timer: Timer?
    /// After a login or restart, a running night locks only after this grace period, so a broken lock can never trap anyone.
    /// Counted from the start of the app: never `lazy`, or the grace begins with the first lock and delays it.
    let startedAt = Date()
    var graceUntil: Date { startedAt.addingTimeInterval(opts.grace ?? (opts.testDisplay == nil ? 120 : 0)) }

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        KeyWindow.takesKeys = opts.testDisplay == nil
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = menuBarMark()
        status.button?.imagePosition = .imageLeading; status.button?.setAccessibilityLabel("Momban")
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
        p.onKey = { [weak self] e in if e.keyCode == 53 { self?.closeMenu(); return true }; return false } // the rest, like Tab, goes to the buttons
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
    /// Set once the lock has closed for this night: when a display comes or goes after that, black at once.
    var lockClosed = false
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
        model.grace = false
        if case .locked = p, Date() < graceUntil { model.grace = true; p = .free(lockAt: model.now.addingTimeInterval(graceUntil.timeIntervalSinceNow), warn: true) }
        model.displayPhase = p
        // menu bar
        var title = ""
        switch p {
        case .free(let at, let warn): if warn { title = " " + fmtCountdown(at.timeIntervalSince(model.now), seconds: false) }
        case .unlocked(let r, let end): if r < end { title = " " + fmtCountdown(r.timeIntervalSince(model.now), seconds: false) }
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
        // dusk
        let lockAt: Date? = { if case .free(let a, true) = p { return a }; if case .unlocked(let r, let e) = p, r < e { return r }; return nil }()
        if case .locked = p {} else { setDusk(lockAt?.timeIntervalSince(model.now)) } // the lock grows out of the dark screen, see showShields
        // shield
        if case .locked = p { showShields() } else { tearDownShields(morning: true) }
    }

    // pill: as wide as its text, arrives from just above
    var pillFrame = NSRect.zero
    var pillShown = false
    func showPillPanel() {
        guard let scr = screens.first else { return }
        if pill == nil {
            let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.alphaValue = 0
            p.level = .statusBar; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.hidesOnDeactivate = false; p.isMovable = false
            p.contentView = NSHostingView(rootView: PillView(m: model))
            pill = p
        }
        let p = pill!, size = p.contentView!.fittingSize, f = scr.visibleFrame
        let frame = NSRect(x: f.maxX - size.width - 8, y: f.maxY - size.height - 4, width: size.width, height: size.height)
        if pillShown {
            if frame != pillFrame { pillFrame = frame; p.setFrame(frame, display: true) }
            return
        }
        pillShown = true; pillFrame = frame
        p.setFrame(reduceMotion ? frame : frame.offsetBy(dx: 0, dy: 8), display: true); p.orderFrontRegardless()
        fade(p, to: 1, Motion.arrive) { if self.pillShown { p.setFrame(self.pillFrame, display: true) } }
        if !reduceMotion { p.animator().setFrame(frame, display: true) }
        model.store.log("pill_shown"); announce(model.pillSpoken)
    }
    func hidePill() {
        guard pillShown, let p = pill else { return }
        pillShown = false
        fade(p, to: 0, Motion.quick) { if !self.pillShown { p.orderOut(nil) } }
    }
    /// Fading is all that ever happens to a window; Reduce motion keeps it, because nothing moves.
    /// `then` runs exactly once, a second late at most: a sleeping display may lose the end of an animation.
    func fade(_ w: NSWindow, to alpha: CGFloat, _ seconds: Double, then: @escaping () -> Void) {
        var done = false
        let finish = { if !done { done = true; then() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 1, execute: finish)
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = seconds; c.timingFunction = CAMediaTimingFunction(name: .easeOut); w.animator().alphaValue = alpha
        }, completionHandler: finish)
    }

    // dusk: a window over each screen that lets every click through
    var duskSeen = Date.distantPast
    var duskNow: Dusk?   // what was painted last, without Increase contrast
    func setDusk(_ left: TimeInterval?) {
        let dim = model.cfg.dimSeconds
        var paint: ((DuskView) -> Void)?
        duskNow = nil
        if let left {
            if moreContrast { let a = plainDim(left: left, dim: dim); if a > 0 { paint = { $0.dim(a) } } }
            else if let d = Dusk(left: left, dim: dim, still: reduceMotion) { duskNow = d; paint = { $0.show(d) } }
        }
        guard let paint else { // five more minutes, for example: it gets light again, but not with a jolt
            let going = dims; dims = []
            for w in going { fade(w, to: 0, Motion.arrive) { w.orderOut(nil) } }
            return
        }
        let new = dims.isEmpty
        if new {
            builtFor = screenLayout()
            for s in screens {
                let w = NSWindow(contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
                w.isReleasedWhenClosed = false; w.animationBehavior = .none
                w.backgroundColor = .clear; w.isOpaque = false; w.hasShadow = false; w.ignoresMouseEvents = true
                w.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1)
                w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                if opts.testDisplay == nil || opts.likeLive { w.sharingType = .none } // agents work from screenshots: they see the screen without it
                w.contentView = DuskView(frame: NSRect(origin: .zero, size: s.frame.size))
                w.setFrame(s.frame, display: false); dims.append(w)
            }
        }
        for w in dims { paint(w.contentView as! DuskView) }
        if new { // comes in softly after a login in its middle, at once when only a display came or went
            let back = Date().timeIntervalSince(duskSeen) < 2
            for w in dims { w.alphaValue = back ? 1 : 0; w.orderFrontRegardless(); if !back { fade(w, to: 1, Motion.night) {} } }
        }
        duskSeen = Date()
    }
    func tearDownDims() { dims.forEach { $0.orderOut(nil) }; dims = []; duskNow = nil }

    // shield
    func showShields() {
        let from: CGFloat = lockClosed ? 1 : 0
        lockClosed = true
        if screens.isEmpty { return } // nothing to cover; the next tick with a display does it
        if shields.isEmpty {
            model.store.log("shield_up")
            builtFor = screenLayout()
            let kiosk = opts.testDisplay == nil
            // Fades in on top of the dimmed screen, so it never gets brighter first.
            // When a display came or went during the lock, black at once.
            shieldsSince = Date()
            for (i, s) in screens.enumerated() {
                let w = KeyWindow(contentRect: s.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
                w.becomesKeyOnlyIfNeeded = false; w.hidesOnDeactivate = false; w.animationBehavior = .none // macOS would shrink it on the way out
                w.backgroundColor = .black; w.isOpaque = true
                w.level = kiosk ? NSWindow.Level(rawValue: Int(CGShieldingWindowLevel())) : .statusBar
                w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
                let lock = PointerlessView(rootView: LockView(m: model, main: i == 0)), base = NSView(frame: NSRect(origin: .zero, size: s.frame.size))
                lock.frame = base.bounds; lock.autoresizingMask = [.width, .height]; base.addSubview(lock); w.contentView = base
                if from < 1, let d = duskNow { // the last of the light lies on the black and goes out with the words coming
                    let ember = DuskView(frame: lock.frame); ember.autoresizingMask = lock.autoresizingMask; w.contentView!.addSubview(ember)
                    ember.show(d); ember.goOut(Motion.night)
                    DispatchQueue.main.asyncAfter(deadline: .now() + Motion.night + 0.5) { ember.removeFromSuperview() }
                }
                w.alphaValue = from // it takes keys and clicks from the first moment, only the black comes slowly
                w.setFrame(s.frame, display: true)
                w.onKey = { [weak self] e in
                    if !kiosk { return true } // on the stage the words come from a file; a real key was meant for another app
                    self?.model.key(e.characters ?? "", isBackspace: e.keyCode == 51, isEscape: e.keyCode == 53)
                    return true
                }
                shields.append(w)
            }
            for w in shields { w.orderFrontRegardless(); if from < 1 { fade(w, to: 1, Motion.night) { w.alphaValue = 1; self.tearDownDims() } } }
            if from == 1 { tearDownDims() }
            hidePill(); closeMenu(); hidePointer(true)
            announce("Gute Nacht. Nachtruhe bis \(model.nightEnds). Zum vorzeitigen Entsperren einfach lostippen.")
        }
        if opts.testDisplay == nil {
            if !NSApp.isActive { NSApp.activate(ignoringOtherApps: true) }
            let want: NSApplication.PresentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit, .disableSessionTermination, .disableHideApplication, .disableAppleMenu]
            if NSApp.presentationOptions != want { NSApp.presentationOptions = want }
        }
        for w in shields {
            if !w.isVisible { w.orderFrontRegardless() }
            if w.alphaValue < 1, Date().timeIntervalSince(shieldsSince) > 2 * Motion.night { w.alphaValue = 1 } // black even if the animation got lost
        }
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
    /// The lock's own windows always go at once, and with them the keys, the clicks and the hidden pointer.
    /// `morning`: a picture of the lock stays in their place and fades. It takes no keys and no clicks.
    func tearDownShields(morning: Bool = false) {
        // Before anything can return: without a display there are no shields, but the Dock and pointer must come back.
        if opts.testDisplay == nil, NSApp.presentationOptions != [] { NSApp.presentationOptions = [] }
        if morning { lockClosed = false }
        let leaving = shields; shields = []
        for (i, w) in leaving.enumerated() {
            if morning { fadeAway(w, main: i == 0) }
            w.onKey = nil; w.discardCursorRects(); putAway(w)
        }
        hidePointer(false)
        if !leaving.isEmpty { model.store.log("shield_down") }
    }
    func fadeAway(_ shield: NSWindow, main: Bool) {
        let w = NSWindow(contentRect: shield.frame, styleMask: .borderless, backing: .buffered, defer: false) // borderless: never key
        w.isReleasedWhenClosed = false; w.backgroundColor = .black; w.ignoresMouseEvents = true; w.animationBehavior = .none
        w.level = shield.level; w.collectionBehavior = shield.collectionBehavior
        w.contentView = NSHostingView(rootView: LockView(m: model, main: main, shown: true))
        w.alphaValue = shield.alphaValue
        w.setFrame(shield.frame, display: true); w.orderFrontRegardless()
        fade(w, to: 0, Motion.morning) { self.putAway(w) }
    }
    /// AppKit may keep a window that is out of sight, and its views would go on working: after an early unlock
    /// the lock's view was still evaluated twice a second.
    func putAway(_ w: NSWindow) { w.orderOut(nil); w.contentView = nil }
    var pointerHidden = false
    /// There is nothing to click on the lock screen, so no pointer lies on its words.
    func hidePointer(_ hide: Bool) {
        guard opts.testDisplay == nil, hide != pointerHidden else { return }
        pointerHidden = hide; if hide { NSCursor.hide() } else { NSCursor.unhide(); NSCursor.arrow.set() } // or the lock's empty cursor may stick
    }

    /// The gate in the sun, in the menu bar's own colour. Always the same; the time beside it is what changes.
    func menuBarMark() -> NSImage {
        let img = Bundle.main.url(forResource: "MenuBar", withExtension: "svg").flatMap(NSImage.init(contentsOf:)) ?? NSImage(named: NSImage.statusAvailableName)!
        img.size = NSSize(width: 16, height: 16); img.isTemplate = true
        return img
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
