import Foundation

/// The light before the lock: a red glow along the bottom edge while the night comes down from the
/// top. A function of the seconds left; Sources/App/DuskView.swift paints it. Lengths are parts of the screen.
public struct Dusk: Equatable {
    /// How much of it there is, 0 to 1, how far it reaches, and its colour from `dusk-glow` (0) to `dusk-red` (1).
    public var glow, glowHeight, glowWidth, red: Double
    /// The dark from above: how dense at the top, where it ends, how much of that is left at its foot;
    /// its colour goes from black to `dusk-wine` (1) and back.
    public var night, nightFoot, nightLeft, wine: Double

    public static let seconds = 300.0
    /// The last minute, whatever was set: never longer than ten, or people would sit in the dark for hours.
    public static func lastMinute(_ dimSeconds: Int) -> Double { Double(min(600, max(1, dimSeconds))) }
    /// Someone may have set a longer last minute; the glow then starts a little before that.
    public static func start(dim: Double) -> Double { max(seconds, dim * 1.25) }

    /// nil: nothing to see yet. `still`: for Reduce motion, the light changes but stays in its place.
    public init?(left: Double, dim dimSeconds: Int, still: Bool = false) {
        let dim = Dusk.lastMinute(dimSeconds), start = Dusk.start(dim: dim)
        guard left < start else { return nil }
        func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * min(1, max(0, t)) }
        let p = min(1, max(0, (start - left) / (start - dim)))  // the evening: until the last minute
        let t = min(1, max(0, 1 - left / dim)), q = t * t * (3 - 2 * t)  // the last minute
        glow = mix(mix(0, 0.46, p), 0.9, 1 - (1 - q) * (1 - q))
        red = mix(p * 0.6, 1, q)
        glowHeight = still ? 0.5 : mix(mix(0.14, 0.5, p), 0.46, q) + 0.6 * q * (1 - q)
        glowWidth = still ? 1.1 : mix(mix(0.95, 1.1, p), 1.3, q)
        night = mix(p * 0.16, 0.97, q)
        nightFoot = still ? 1 : mix(mix(0.2, 0.6, p), 1.08, q)
        nightLeft = mix(0, 0.6, q)
        wine = min(1, q * 5) * (1 - q * q * q * q)
    }
}

/// With Increase contrast there is no light and no colour: the last minute dims to this much black.
public func plainDim(left: Double, dim dimSeconds: Int) -> Double {
    let dim = Dusk.lastMinute(dimSeconds)
    return left < dim ? 0.65 * min(1, 1 - left / dim) : 0
}
