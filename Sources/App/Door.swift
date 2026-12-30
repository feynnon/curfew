import SwiftUI

// While someone types to get out early, a person holds the door shut from the other side.
// The ring's one line, bent into a floor, a door and a body: the lit floor counts the words.
// Drafts and reasons: design/door, docs/design.md "Typing".

// MARK: - Motion

/// Moves only after a key. Every value runs towards its target; once all are there, `moving` ends
/// and nothing is drawn any more, for as long as the lock is up.
final class DoorMotion: ObservableObject {
    @Published private(set) var moving = false
    private(set) var s = DoorState()
    private var last: Date?

    func reset() { s = DoorState(); last = nil; moving = false }
    func wakeUp() { s.awake = true; go() }
    func letter() { s.kick = max(s.kick, 0.45); go() }
    func pushBack() { s.back = 1; s.kick = 0; go() }
    func word(_ index: Int, of total: Int) {
        s.goal = Double(index) / Double(max(1, total)); s.kick = 1; s.stepGoal = 1 - s.stepGoal; s.over = index >= total
        go()
    }
    private func go() { if !moving { last = nil; moving = true } }

    /// The state at a frame. Two windows may ask for the same frame.
    func at(_ now: Date) -> DoorState {
        guard moving else { return s }
        let dt = last.map { min(0.05, max(0, now.timeIntervalSince($0))) } ?? 0
        last = now
        if reduceMotion { s.jump() } else if dt > 0 { s.step(dt) }
        if s.settled { DispatchQueue.main.async { if self.s.settled { self.moving = false } } }
        return s
    }
}

struct DoorState {
    var goal = 0.0, p = 0.0            // part of the words that is typed; where the door is
    var pose = 0.0                     // 0 leaning … 4 at the end of the floor
    var kick = 0.0, back = 0.0         // a push from this side, one from the other
    var stepGoal = 0.0, step = 0.0     // the legs change places with every word
    var feet = 0.0                     // the soles follow later than the door
    var awake = false, wake = 0.0      // the lock's ring becomes the head
    var over = false, end = 0.0        // the last word: nothing left to stand on

    private var poseGoal: Double { goal < 0.08 ? 0 : goal < 0.3 ? 1 : goal < 0.62 ? 2 : goal < 0.93 ? 3 : 4 }
    var settled: Bool {
        p == goal && feet == goal && pose == poseGoal && step == stepGoal && kick == 0 && back == 0 && (wake == 1 || !awake) && (end == 1 || !over)
    }
    mutating func step(_ dt: Double) {
        func run(_ v: inout Double, _ to: Double, _ part: Double) { v = abs(to - v) < 0.0005 ? to : v + (to - v) * (1 - exp(-dt * 4 / (Motion.push * part))) }
        run(&p, goal, 1); run(&pose, poseGoal, 1.4); run(&kick, 0, 1.2); run(&back, 0, 1.6); run(&step, stepGoal, 0.9); run(&feet, goal, 1.9)
        if awake { wake = min(1, wake + dt / Motion.arrive) }
        if over { end = min(1, end + dt / Motion.fall) }
    }
    /// Reduce motion: every word is a still picture.
    mutating func jump() {
        p = goal; feet = goal; pose = poseGoal; kick = 0; back = 0; stepGoal = 0; step = 0
        if awake { wake = 1 }
        if over { end = 1 }
    }
}

// MARK: - Picture

struct DoorScene: View {
    @ObservedObject var door: DoorMotion
    /// The lock's ring at rest: where the head comes from.
    var ring: CGRect, night: Double
    var body: some View {
        TimelineView(.animation(paused: !door.moving)) { t in
            Canvas { g, size in Self.draw(door.at(t.date), in: g, size, ring: ring, night: night) }
        }.accessibilityHidden(true)
    }

    static func draw(_ s: DoorState, in g: GraphicsContext, _ size: CGSize, ring: CGRect, night: Double) {
        let floor = size.height / 2 - Measure.doorToWord
        let scale = max(0.3, min(1, floor / (Measure.doorHeight + Measure.space6), (size.width - 2 * Measure.space12) / Measure.doorFloor))
        var scene = g
        scene.translateBy(x: size.width / 2 - Measure.doorFloor / 2 * scale, y: floor); scene.scaleBy(x: scale, y: scale)
        let k = s.wake * s.wake * (3 - 2 * s.wake)
        var faded = scene; faded.opacity = k * k
        let head = figure(s, in: faded, headless: s.wake < 1)
        if s.wake < 1 { // on its way from the ring around "Gute Nacht." to the head
            let to = CGPoint(x: size.width / 2 + (head.x - Measure.doorFloor / 2) * scale, y: floor + head.y * scale)
            let r = mix(ring.width / 2, Person.head * scale, k), c = CGPoint(x: mix(ring.midX, to.x, k), y: mix(ring.midY, to.y, k))
            let circle = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            var from = g; from.opacity = 1 - k; var into = g; into.opacity = k
            from.stroke(circle, with: .color(Ink.track), lineWidth: Measure.strokeTrack)
            into.stroke(circle, with: .color(Ink.ink), lineWidth: Measure.strokeFigure * scale)
            if night > 0 {
                let arc = Path { $0.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(1, night)), clockwise: false) }
                from.stroke(arc, with: .linearGradient(Gradient(colors: [Ink.sunHigh, Ink.sunLow]), startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)), style: StrokeStyle(lineWidth: Measure.strokeArc, lineCap: .round))
            }
        }
    }

    /// Floor, person, door, in a space with the floor at y 0 and its left end at x 0. Returns the middle of the head.
    @discardableResult
    static func figure(_ s: DoorState, in g: GraphicsContext, headless: Bool) -> CGPoint {
        let way = Measure.doorFloor - Person.room
        let lit = way * s.p, x = lit + 7 * s.kick - 16 * s.back
        let lag = way * (s.feet - s.p)
        var b = Person.at(s.pose).walking(s.pose < 0.5 ? 0 : s.step)
        if s.end == 0 { b.keepHeels(within: Measure.doorFloor - x - 4 - lag) }
        func line(_ a: CGPoint, _ b: CGPoint, _ c: Color, _ w: CGFloat) {
            g.stroke(Path { $0.move(to: a); $0.addLine(to: b) }, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round))
        }
        line(CGPoint(x: 0, y: 0), CGPoint(x: Measure.doorFloor, y: 0), Ink.track, Measure.strokeTrack)
        if s.p > 0 { line(CGPoint(x: 0, y: 0), CGPoint(x: lit, y: 0), Ink.sunLow, Measure.strokeArc) }

        // One moment on nothing, then down.
        let fall = min(1, max(0, (s.end - 0.22) / 0.6))
        let at = CGPoint(x: x + 2 + 18 * min(1, s.end / 0.22), y: -3 + 190 * fall * fall)
        var body = g; body.opacity = g.opacity * min(1, max(0, 1.6 - 1.6 * fall))
        body.drawLayer { b.draw(in: $0, at: at, feet: lag + 14 * s.back - 5 * s.kick, headless: headless) }

        line(CGPoint(x: x, y: -2), CGPoint(x: x, y: -Measure.doorHeight), Ink.sunHigh, Measure.strokeArc)
        line(CGPoint(x: x - 11, y: -82), CGPoint(x: x - 3, y: -82), Ink.sunHigh, Measure.strokeArc) // the handle
        return CGPoint(x: at.x + b.head.x, y: at.y - b.head.y)
    }
}
private func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
private func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: mix(a.x, b.x, t), y: mix(a.y, b.y, t)) }

/// The person from the side. Joints relative to the door: x away from it, y up from the floor.
struct Person {
    var head, neck, hip: CGPoint
    var arm, farArm: [CGPoint]  // elbow, hand
    var leg, farLeg: [CGPoint]  // knee, ankle, toe

    static let head: CGFloat = 13
    /// Floor behind the door when the last word comes: too short to stand on.
    static let room: CGFloat = 32

    private init(_ j: [CGFloat]) {
        let p = stride(from: 0, to: j.count, by: 2).map { CGPoint(x: j[$0], y: j[$0 + 1]) }
        (head, neck, hip, arm, farArm, leg, farLeg) = (p[0], p[1], p[2], Array(p[3...4]), Array(p[5...6]), Array(p[7...9]), Array(p[10...12]))
    }
    static let poses = [
        // the back on the door, one sole too, a hand in the pocket: no effort at all
        Person([22, 134, 15, 109, 19, 66, 14, 86, 27, 70, 18, 86, 30, 70, 43, 48, 12, 27, 7, 37, 26, 35, 31, 5, 43, 5]),
        // still the back, but the heels dig in
        Person([27, 116, 15, 94, 21, 51, 21, 71, 8, 54, 27, 72, 12, 50, 52, 45, 66, 5, 77, 9, 56, 38, 80, 5, 91, 9]),
        // turned round, both hands on it
        Person([36, 113, 44, 92, 76, 62, 26, 78, 6, 92, 28, 92, 6, 106, 66, 30, 92, 5, 80, 3, 104, 36, 130, 6, 119, 2]),
        // the whole weight, almost lying in it
        Person([22, 89, 38, 74, 80, 52, 32, 52, 6, 60, 20, 58, 6, 78, 84, 24, 114, 5, 102, 2, 116, 34, 150, 7, 140, 1]),
        // no floor left
        Person([41, 121, 46, 98, 50, 56, 25, 84, 6, 100, 27, 98, 6, 114, 27, 34, 32, 9, 22, 4, 72, 32, 98, 44, 104, 54]),
    ]
    static func at(_ pose: Double) -> Person {
        let i = min(poses.count - 2, max(0, Int(pose))), t = CGFloat(pose) - CGFloat(i), a = poses[i], b = poses[i + 1]
        func m(_ x: [CGPoint], _ y: [CGPoint]) -> [CGPoint] { zip(x, y).map { mix($0, $1, t) } }
        var o = a
        o.head = mix(a.head, b.head, t); o.neck = mix(a.neck, b.neck, t); o.hip = mix(a.hip, b.hip, t)
        o.arm = m(a.arm, b.arm); o.farArm = m(a.farArm, b.farArm); o.leg = m(a.leg, b.leg); o.farLeg = m(a.farLeg, b.farLeg)
        return o
    }
    /// A step: the legs change places.
    func walking(_ t: Double) -> Person {
        var o = self
        o.leg = zip(leg, farLeg).map { mix($0, $1, CGFloat(t)) }; o.farLeg = zip(farLeg, leg).map { mix($0, $1, CGFloat(t)) }
        return o
    }
    /// The heels stop where the floor ends, the body goes on.
    mutating func keepHeels(within room: CGFloat) {
        func keep(_ l: inout [CGPoint], _ room: CGFloat) {
            guard l[1].y <= 14 else { return } // a raised foot needs no floor
            let over = max(0, l[1].x - max(room, 30))
            l[0].x -= over * 0.55; l[0].y += over * 0.06; l[1].x -= over; l[2].x -= over
        }
        keep(&leg, room - 13); keep(&farLeg, room)
    }

    func draw(in g: GraphicsContext, at o: CGPoint, feet: CGFloat, headless: Bool) {
        func p(_ j: CGPoint, _ follow: CGFloat = 0) -> CGPoint { CGPoint(x: o.x + j.x + follow * feet, y: o.y - j.y) }
        func limb(_ l: [CGPoint]) -> Path { Self.bent([p(hip), p(l[0], 0.5), p(l[1], 1), p(l[2], 1)]) }
        func reach(_ a: [CGPoint]) -> Path { Self.bent([p(CGPoint(x: neck.x, y: neck.y - 5)), p(a[0]), p(a[1])]) }
        /// Outlined: first in ink, then the black inside.
        func shape(_ parts: [(Path, CGFloat)]) {
            for (d, w) in parts { g.stroke(d, with: .color(Ink.ink), style: StrokeStyle(lineWidth: w + 2 * Measure.strokeFigure, lineCap: .round, lineJoin: .round)) }
            for (d, w) in parts { g.stroke(d, with: .color(Ink.ground), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
        }
        shape([(reach(farArm), 7)])
        shape([(limb(farLeg), 10)])
        shape([(Self.bent([p(neck), p(hip)]), 18), (limb(leg), 10)])
        shape([(reach(arm), 7)])
        guard !headless else { return }
        let c = p(head), circle = Path(ellipseIn: CGRect(x: c.x - Self.head, y: c.y - Self.head, width: 2 * Self.head, height: 2 * Self.head))
        g.fill(circle, with: .color(Ink.ground)); g.stroke(circle, with: .color(Ink.ink), lineWidth: Measure.strokeFigure)
    }
    /// Limbs bend like limbs, not like sticks.
    static func bent(_ q: [CGPoint]) -> Path {
        Path { d in
            d.move(to: q[0])
            for i in 1..<q.count - 1 { d.addLine(to: mix(q[i], q[i - 1], 0.3)); d.addQuadCurve(to: mix(q[i], q[i + 1], 0.3), control: q[i]) }
            d.addLine(to: q[q.count - 1])
        }
    }
}
