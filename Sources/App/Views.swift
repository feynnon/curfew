import AppKit
import SwiftUI

// How everything looks and moves. Rules and reasons: docs/design.md. Values: Tokens.swift.

extension View {
    func type(_ s: TextStyle, _ c: Color = Ink.ink) -> some View { font(hostGrotesk(s)).tracking(s.tracking).foregroundColor(c) }
}
/// `.custom(size:)` grows with macOS' text size where the system offers it to apps.
func hostGrotesk(_ s: TextStyle) -> Font {
    if NSFont(name: "Host Grotesk", size: s.size) != nil { return .custom("Host Grotesk", size: s.size).weight(s.weight) } // not a token
    return .system(size: s.size, weight: s.weight)
}
var stillForTest = false // stage only: --reduce-motion
var contrastForTest = false // stage only: --more-contrast
var moreContrast: Bool { contrastForTest || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast }
var reduceMotion: Bool { stillForTest || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

/// For VoiceOver, about things that appear without being asked for.
func announce(_ text: String) {
    guard NSWorkspace.shared.isVoiceOverEnabled else { return }
    NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                         userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
}

// MARK: - Ring

/// The one motif. The arc shows how much is over: of the countdown, the night, the words.
struct Ring: View {
    var progress: Double; var size: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(Ink.track, lineWidth: Measure.strokeTrack)
            if progress > 0 { Arc(from: 0, to: min(1, max(0.001, progress))) }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}
/// The one line with a colour: gold at the top of the ring, amber at its foot, however long the arc is.
struct Arc: View {
    var from: Double; var to: Double
    var body: some View {
        let sun = LinearGradient(colors: [Ink.sunHigh, Ink.sunLow], startPoint: .trailing, endPoint: .leading) // turned with the circle
        Circle().trim(from: from, to: to).stroke(sun, style: StrokeStyle(lineWidth: Measure.strokeArc, lineCap: .round)).rotationEffect(.degrees(-90))
    }
}

/// 24-hour dial: midnight on top, the Nachtruhe as an arc, a dot for now.
struct DayDial: View {
    var start: Int; var end: Int; var now: Date; var size: CGFloat
    var body: some View {
        let s = Double(start) / 1440, e = Double(end) / 1440, r = size / 2
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        let dot = at(Double(c.hour! * 3600 + c.minute! * 60 + c.second!) / 86400, r)
        ZStack {
            Circle().stroke(Ink.track, lineWidth: Measure.strokeTrack)
            if e > s { Arc(from: s, to: e) } else { Arc(from: s, to: 1); Arc(from: 0, to: e) }
            Circle().fill(Ink.sunHigh).frame(width: Measure.dot, height: Measure.dot).offset(dot)
            ForEach([0, 6, 12, 18], id: \.self) { h in
                Text(String(format: "%02d", h)).type(.label, Ink.inkMuted).fixedSize().offset(at(Double(h) / 24, r - Measure.space4))
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
    func at(_ day: Double, _ r: CGFloat) -> CGSize {
        let a = day * 2 * .pi - .pi / 2
        return CGSize(width: r * cos(a), height: r * sin(a))
    }
}

// MARK: - Button

func corners(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }

struct TextButton: ButtonStyle {
    var primary = false, small = false
    @SwiftUI.State private var hover = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.type(small ? .caption : .body, primary ? Ink.onInk : Ink.ink).lineLimit(1)
            .padding(.horizontal, Measure.space4)
            .frame(maxWidth: small ? nil : .infinity, minHeight: small ? Measure.buttonSmall : Measure.button)
            .background(corners(Measure.radiusControl).fill(primary ? Ink.ink : hover ? Ink.press : .clear))
            .overlay(corners(Measure.radiusControl).strokeBorder(primary ? .clear : Ink.line, lineWidth: Measure.strokeHair))
            .contentShape(corners(Measure.radiusControl))
            .opacity(c.isPressed ? 0.7 : 1)
            .onHover { hover = $0 }
            .animation(.easeOut(duration: Motion.quick), value: hover)
    }
}

// MARK: - Pill

/// Built like a macOS notification: the ring where the icon would be, two lines, what can be done.
struct PillView: View {
    @ObservedObject var m: Model
    @SwiftUI.State var hoverX = false
    var body: some View {
        let i = m.pillInfo
        HStack(spacing: Measure.space3) {
            Ring(progress: 1 - i.left / i.total, size: Measure.ringPill)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(i.title) \(fmtCountdown(i.left))").type(.body)
                Text(i.sub).type(.caption, Ink.inkMuted)
            }.lineLimit(1).accessibilityElement(children: .ignore).accessibilityLabel(m.pillSpoken)
            Spacer(minLength: Measure.space3)
            if m.canExtend {
                Button("+\(m.cfg.extendMinutes) Minuten") { m.doExtend() }.buttonStyle(TextButton(small: true))
            }
            Button(action: { if let t = m.pillTarget { m.dismissPill(target: t) } }) {
                Cross().stroke(hoverX ? Ink.ink : Ink.inkMuted, style: StrokeStyle(lineWidth: Measure.strokeTrack, lineCap: .round)).frame(width: 8, height: 8)
                    .frame(width: Measure.buttonSmall, height: Measure.buttonSmall)
                    .background(corners(Measure.radiusControl).fill(hoverX ? Ink.press : .clear)).contentShape(Rectangle())
            }.buttonStyle(.plain).onHover { hoverX = $0 }.accessibilityLabel("Ausblenden").help("Bis zur nächsten Erinnerung ausblenden")
        }
        .padding(.leading, Measure.space4).padding(.trailing, Measure.space3)
        .frame(minWidth: Measure.pillWidth, minHeight: Measure.pillHeight)
        .background(corners(Measure.radiusNotice).fill(Ink.ground))
        .overlay(corners(Measure.radiusNotice).strokeBorder(Ink.hairline, lineWidth: Measure.strokeHair))
        .fixedSize()
        .padding(Measure.space2)
    }
}
struct Cross: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
    }
}

extension Model {
    var pillTarget: Date? {
        switch displayPhase { case .free(let a, _): return a; case .unlocked(let r, _): return r; default: return nil }
    }
    var pillInfo: (title: String, sub: String, left: Double, total: Double) {
        switch displayPhase {
        case .free(let at, _):
            let left = at.timeIntervalSince(now)
            if grace { return ("Gesperrt wird in", "Nachtruhe bis \(nightEnds)", left, 120) }
            let extended = state.extendedNight != nil && (currentOrNextNight(cfg, now: now).map { $0.key == state.extendedNight } ?? false)
            let sub = left <= 60 ? "Gleich ist Schluss" : extended ? "Verlängert bis \(hm.string(from: at))" : left <= Double(cfg.extendWindowMinutes * 60) ? (canExtend ? "Einmal pro Abend verlängerbar" : "Zeit, zum Ende zu kommen") : "Zeit, langsam abzuschließen"
            return ("Nachtruhe in", sub, left, Double(cfg.warnMinutes * 60))
        case .unlocked(let r, _):
            return ("Wieder gesperrt in", "Vorzeitig entsperrt", r.timeIntervalSince(now), Double(cfg.freeMinutes * 60))
        default: return ("", "", 1, 1)
        }
    }
    var pillSpoken: String { let i = pillInfo; return "\(i.title) \(spokenDuration(i.left)). \(i.sub)" }
}

// MARK: - Lock screen

struct LockView: View {
    @ObservedObject var m: Model
    var main: Bool
    @SwiftUI.State private var shown: Bool
    init(m: Model, main: Bool, shown: Bool = false) { self.m = m; self.main = main; _shown = SwiftUI.State(initialValue: shown) }
    var typing: Bool { main && m.typingStarted }

    var body: some View {
        GeometryReader { g in
            let ring = min(Measure.ringLock, g.size.height * 0.5), y = g.size.height * 0.48
            ZStack {
                Ink.ground
                Group {
                    if typing {
                        // The ring itself becomes the head, so nothing fades over it unless it may not move.
                        DoorScene(door: m.door, ring: CGRect(x: (g.size.width - ring) / 2, y: y - ring / 2, width: ring, height: ring), night: m.nightProgress)
                            .transition(reduceMotion ? .opacity : .identity)
                        if !m.typedAll { word.transition(.opacity) }
                    } else {
                        Ring(progress: m.nightProgress, size: ring).position(x: g.size.width / 2, y: y).transition(reduceMotion ? .opacity : .identity)
                        rest.frame(width: ring - 2 * Measure.space8).position(x: g.size.width / 2, y: y).transition(.opacity)
                    }
                    if main && !m.typedAll {
                        Text(typing ? "Danach \(m.cfg.freeMinutes) Minuten frei · Esc löscht das Wort" : "Zum vorzeitigen Entsperren einfach lostippen")
                            .type(.caption, Ink.inkMuted).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).padding(Measure.space12)
                    }
                }.opacity(shown ? 1 : 0)
            }.animation(.easeOut(duration: Motion.quick), value: typing).animation(.easeOut(duration: Motion.quick), value: m.typedAll)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeOut(duration: Motion.night / 2).delay(Motion.night / 2)) { shown = true } }
    }

    var rest: some View {
        VStack(spacing: Measure.space2) {
            Text("Gute Nacht.").type(.display).lineLimit(1).minimumScaleFactor(0.6)
            Text("Nachtruhe bis \(m.nightEnds)").type(.title, Ink.inkMuted)
            Text("Deine Agents arbeiten weiter.").type(.body, Ink.inkMuted)
        }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).accessibilityElement(children: .combine)
    }

    var word: some View {
        let w = m.words.isEmpty ? "" : m.words[min(m.index, m.words.count - 1)]
        let n = m.typed.count
        return VStack(spacing: Measure.space8) {
            HStack(alignment: .firstTextBaseline, spacing: Measure.space12) {
                Text(m.index > 0 ? m.words[m.index - 1] : "").type(.wordSide, Ink.inkDim).frame(maxWidth: .infinity, alignment: .trailing)
                Text("\(Text(w.prefix(n)).foregroundColor(m.wrong ? Ink.inkMuted : Ink.ink))\(Text(w.dropFirst(n)).foregroundColor(Ink.inkMuted))")
                    .font(hostGrotesk(.word)).tracking(TextStyle.word.tracking).minimumScaleFactor(0.4).layoutPriority(1)
                    .modifier(Shake(n: reduceMotion ? 0 : CGFloat(m.shake))).animation(.linear(duration: Motion.shake), value: m.shake)
                Text(m.index + 1 < m.words.count ? m.words[m.index + 1] : "").type(.wordSide, Ink.inkMuted).frame(maxWidth: .infinity, alignment: .leading)
            }.lineLimit(1)
            Text("\(m.index) von \(m.words.count) Wörtern").type(.caption, Ink.inkMuted)
        }
        .padding(.horizontal, Measure.space12)
        .accessibilityElement(children: .ignore).accessibilityLabel(m.spokenWord)
    }
}
struct Shake: GeometryEffect {
    var n: CGFloat
    var animatableData: CGFloat { get { n } set { n = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 8 * sin(n * .pi * 4), y: 0)) }
}

extension Model {
    /// The night, not the lock: if the screen is free earlier (for agents), that is nobody's invitation to come back.
    var nightEnds: String { runningNight(cfg, state, now: now).map { hm.string(from: $0.end) } ?? cfg.end }
    var nightProgress: Double {
        guard let n = runningNight(cfg, state, now: now) else { return 0 }
        return now.timeIntervalSince(n.start) / n.end.timeIntervalSince(n.start)
    }
    /// Every word is there; until the lock opens, a moment later, only the door is left.
    var typedAll: Bool { typingStarted && index >= words.count }
    var spokenWord: String { index < words.count ? "\(words[index]). Wort \(index + 1) von \(words.count)" : "" }
}

// MARK: - Menu

struct MenuView: View {
    @ObservedObject var m: Model
    var close: () -> Void
    var body: some View {
        VStack(spacing: Measure.space6) {
            ZStack {
                if case .free = m.phase, let a = parseHM(m.cfg.start), let b = parseHM(m.cfg.end) { DayDial(start: a, end: b, now: m.now, size: Measure.ringMenu) }
                else { Ring(progress: progress, size: Measure.ringMenu) }
                VStack(spacing: 0) {
                    centre.lineLimit(1).minimumScaleFactor(0.6)
                    Text(caption).type(.caption, Ink.inkMuted).multilineTextAlignment(.center)
                }.frame(width: Measure.ringMenu - 2 * Measure.space8).accessibilityElement(children: .ignore).accessibilityLabel(spoken)
            }.padding(.top, Measure.space2)
            VStack(spacing: Measure.space3) {
                row("Nachtruhe", "\(m.cfg.start)–\(m.cfg.end)")
                row("Entsperren", "\(m.cfg.words) Wörter")
                row("Erinnerung", "\(m.cfg.warnMinutes) min vorher")
                if !m.cfg.pending.isEmpty { Ink.hairline.frame(height: Measure.strokeHair) }
                ForEach(m.cfg.pending, id: \.field) { p in row(waiting(p), "ab \(dayTime.string(from: p.effectiveAt))") }
            }
            if m.phase != .off { actions }
            Text("Einstellen mit momban set oder per Agent").type(.caption, Ink.inkMuted).multilineTextAlignment(.center)
        }
        .padding(Measure.space6).frame(width: Measure.menuWidth)
        .background(corners(Measure.radiusWindow).fill(Ink.ground))
        .overlay(corners(Measure.radiusWindow).strokeBorder(Ink.hairline, lineWidth: Measure.strokeHair))
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Nachtruhe, but the screen is already free (for agents): nothing to lock until tomorrow evening.
    var screenFree: Bool { if case .free = m.phase { return runningNight(m.cfg, m.state, now: m.now) != nil }; return false }

    @ViewBuilder var actions: some View {
        if screenFree { Text("Der Bildschirm ist frei für Agents.").type(.body) }
        else if case .free = m.phase {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Measure.space3) { buttons }
                VStack(spacing: Measure.space2) { buttons }
            }
        }
    }
    @ViewBuilder var buttons: some View {
        if m.canExtend { Button("+\(m.cfg.extendMinutes) Minuten") { m.doExtend(); close() }.buttonStyle(TextButton(primary: true)) }
        Button("Jetzt sperren") { m.doLockNow(); close() }.buttonStyle(TextButton(primary: !m.canExtend))
    }

    var left: Double? {
        switch m.phase {
        case .free(let at, _): return screenFree ? nil : at.timeIntervalSince(m.now)
        case .unlocked(let r, _): return r.timeIntervalSince(m.now)
        default: return nil
        }
    }
    var progress: Double {
        switch m.phase {
        case .unlocked(let r, _): return 1 - r.timeIntervalSince(m.now) / Double(m.cfg.freeMinutes * 60)
        case .locked: return m.nightProgress
        default: return 0
        }
    }
    var centre: Text {
        func big(_ s: String) -> Text { Text(s).font(hostGrotesk(.time)).tracking(TextStyle.time.tracking).foregroundColor(Ink.ink) }
        guard let left else { return big(m.phase == .off ? "Aus" : m.nightEnds) }
        return durationParts(left, seconds: false).enumerated().reduce(Text("")) { t, p in
            Text("\(t)\(big(p.element.value))\(Text(" " + p.element.unit + (p.offset == 0 && left >= 3600 ? "  " : "")).font(hostGrotesk(.body)).foregroundColor(Ink.inkMuted))")
        }
    }
    var caption: String {
        if screenFree { return "Ende der Nachtruhe" }
        switch m.phase {
        case .free: return "bis zur Nachtruhe"
        case .unlocked: return "bis zur Sperre"
        case .locked: return "Ende der Nachtruhe"
        case .off: return "Es wird nicht gesperrt"
        }
    }
    var spoken: String { left.map { "Noch \(spokenDuration($0)) \(caption)" } ?? (m.phase == .off ? "Momban ist aus" : "Nachtruhe bis \(m.nightEnds)") }

    func row(_ a: String, _ b: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Measure.space3) {
            Text(a).type(.body).frame(maxWidth: .infinity, alignment: .leading)
            Text(b).type(.body, Ink.inkMuted).multilineTextAlignment(.trailing).layoutPriority(1)
        }.accessibilityElement(children: .combine)
    }
    /// A change that waits 24 hours, in words: "Beginn 22:30", "YouTube 90 min".
    func waiting(_ p: Config.Pending) -> String {
        let (name, unit): (String, String) = [
            "start": ("Beginn", ""), "end": ("Ende", ""), "screenEnd": ("Bildschirm frei", ""), "words": ("Entsperren", " Wörter"),
            "freeMinutes": ("Frei danach", " min"), "warnMinutes": ("Erinnerung", " min"), "extendMinutes": ("Verlängerung", " min"),
            "extendWindowMinutes": ("Verlängerbar", " min"), "dimSeconds": ("Abdunkeln", " s"), "youtubeMinutes": ("YouTube", " min"),
            "linkedinMinutes": ("LinkedIn", " min"), "linkedinPosts": ("LinkedIn", " Beiträge"),
        ][p.field] ?? (p.field, "")
        if p.field == "enabled" { return p.value == "true" ? "Momban an" : "Momban aus" }
        return "\(name) \(p.value)\(unit)"
    }
}
