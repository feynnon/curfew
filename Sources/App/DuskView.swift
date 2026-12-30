import AppKit
import SwiftUI

// The light over the screen in the last minutes before the lock. How much there is of it and when:
// Sources/Core/Dusk.swift. Two gradients, set again with every tick of the app and never animated:
// an animation over the whole screen would keep the graphics chip busy for minutes.

final class DuskView: NSView {
    private let night = CAGradientLayer(), glow = CAGradientLayer()
    private static let red = rgb(Ink.duskGlow), deep = rgb(Ink.duskRed), wine = rgb(Ink.duskWine)

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        glow.type = .radial; glow.startPoint = CGPoint(x: 0.5, y: 0) // the middle of the bottom edge
        night.startPoint = CGPoint(x: 0.5, y: 1)
        for l in [night, glow] { l.frame = bounds; l.autoresizingMask = [.layerWidthSizable, .layerHeightSizable] }
        layer!.addSublayer(night); layer!.addSublayer(glow) // the glow lies on the night, or it would flare up on the lock's black
    }
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ p: NSPoint) -> NSView? { nil }

    func show(_ d: Dusk) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let stops = stride(from: 0.0, through: 1, by: 0.1).map { $0 }, places = stops.map { NSNumber(value: $0) }
        let colour = Self.mix(Self.red, Self.deep, d.red), dark = Self.wine.map { $0 * d.wine }
        glow.locations = places; night.locations = places
        glow.colors = stops.map { Self.cg(colour, d.glow * (1 - smooth($0))) }
        glow.endPoint = CGPoint(x: 0.5 + d.glowWidth, y: d.glowHeight)
        night.colors = stops.map { Self.cg(dark, d.night * (1 - smooth($0) * (1 - d.nightLeft))) }
        night.endPoint = CGPoint(x: 0.5, y: 1 - d.nightFoot)
        CATransaction.commit()
    }
    /// Only black, for Increase contrast.
    func dim(_ alpha: Double) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        glow.colors = nil; night.colors = [Self.cg([0, 0, 0], alpha), Self.cg([0, 0, 0], alpha)]; night.locations = nil
        CATransaction.commit()
    }
    /// The lock is black already; what is left of the glow goes out along the edge.
    func goOut(_ seconds: Double) {
        guard let from = glow.colors as? [CGColor] else { return }
        night.isHidden = true
        let to = from.map { $0.copy(alpha: 0)! }, end = CGPoint(x: 0.5 + (glow.endPoint.x - 0.5) * 0.6, y: glow.endPoint.y * 0.17)
        var steps = [("colors", from as Any, to as Any)]
        if !reduceMotion { steps.append(("endPoint", glow.endPoint, end)) }
        for (key, a, b) in steps {
            let m = CABasicAnimation(keyPath: key); m.fromValue = a; m.toValue = b; m.duration = seconds
            m.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); glow.add(m, forKey: key)
        }
        CATransaction.begin(); CATransaction.setDisableActions(true); glow.colors = to; CATransaction.commit()
    }

    private func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
    private static func rgb(_ c: Color) -> [Double] { let n = NSColor(c).usingColorSpace(.sRGB)!; return [n.redComponent, n.greenComponent, n.blueComponent].map(Double.init) }
    private static func mix(_ a: [Double], _ b: [Double], _ t: Double) -> [Double] { zip(a, b).map { $0 + ($1 - $0) * t } }
    private static func cg(_ c: [Double], _ alpha: Double) -> CGColor { CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: alpha) }
}
