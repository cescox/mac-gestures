import CoreGraphics
import Foundation
import struct Recognition.Displacement

/// How far the pointer moves for a finger's travel at a Tracking speed: IOHIDFamily's parametric
/// acceleration on the trackpad drivers' curves, which a posted event skips. macOS reads a frame's
/// travel as made in its own speed frame, whatever the trackpad's.
struct PointerAcceleration {
    private let curve: Curve

    /// `trackingSpeed` as the Trackpad pane stores it, on the curves' own scale.
    init(trackingSpeed: Double) {
        curve = Curve(at: trackingSpeed)
    }

    /// The pointer's move in points, y downwards as on the screen, for `travel` made over `frames`
    /// touch frames of `frame` seconds each. One gain per frame, from that frame's speed.
    func points(for travel: Displacement, frame: TimeInterval, frames: Int = 1) -> CGVector {
        let counts = (dx: travel.dx.value * Self.countsPerMillimetre,
                      dy: travel.dy.value * Self.countsPerMillimetre)
        let gain = gain(countsInAFrame: hypot(counts.dx, counts.dy) / Double(frames), frame: frame)
        return CGVector(dx: counts.dx * gain, dy: -counts.dy * gain)
    }

    /// Points per count. macOS floors a frame's counts before reading its speed, and below one
    /// count the curve tends to its linear term.
    private func gain(countsInAFrame counts: Double, frame: TimeInterval) -> Double {
        let speed = counts.rounded(.down) * Self.speedFrame / frame
        guard speed > 0 else { return curve.linear * Self.cursorScale / Self.resolution }
        let x = speed * Self.frameRate / Self.resolution
        return curve.f(x) * (Self.cursorScale / Self.frameRate) / speed
    }

    /// The trackpad's counts per inch, which the touch stream's millimetres land on.
    private static let resolution = 400.0
    private static let countsPerMillimetre = resolution / 25.4
    /// The span macOS reads a frame's travel as made in.
    private static let speedFrame = 0.008
    /// IOHIDFamily's `FRAME_RATE` and `kCursorScale`, which put the curve on points.
    private static let frameRate = 67.0
    private static let cursorScale = 96.0

    /// One Tracking speed's curve: a polynomial, its tangent from `tangentFrom`, then a square
    /// root matched to the tangent from `rootFrom`. Each gain is applied as `(g·x)ⁿ`.
    private struct Curve {
        let linear, parabolic, cubic, tangentFrom, rootFrom: Double

        func f(_ x: Double) -> Double {
            func polynomial(_ x: Double) -> Double {
                linear * x + pow(parabolic * x, 2) + pow(cubic * x, 3)
            }
            guard x > tangentFrom else { return polynomial(x) }
            let slope = linear + 2 * tangentFrom * pow(parabolic, 2)
                + 3 * pow(tangentFrom, 2) * pow(cubic, 3)
            let offset = polynomial(tangentFrom) - slope * tangentFrom
            guard x > rootFrom else { return slope * x + offset }
            let atRoot = slope * rootFrom + offset
            let rootSlope = 2 * atRoot * slope
            return (rootSlope * x + atRoot * atRoot - rootSlope * rootFrom).squareRoot()
        }

        /// Every parameter interpolated between the two rows around `speed`, as macOS does; the
        /// end rows hold past either end.
        init(at speed: Double) {
            let table = Self.table
            guard let above = table.firstIndex(where: { $0.index > speed }) else {
                self = table[table.count - 1].curve
                return
            }
            guard above > 0 else {
                self = table[0].curve
                return
            }
            let (low, high) = (table[above - 1], table[above])
            let share = (speed - low.index) / (high.index - low.index)
            func mix(_ value: KeyPath<Curve, Double>) -> Double {
                low.curve[keyPath: value] + share * (high.curve[keyPath: value] - low.curve[keyPath: value])
            }
            self.init(
                linear: mix(\.linear), parabolic: mix(\.parabolic), cubic: mix(\.cubic),
                tangentFrom: mix(\.tangentFrom), rootFrom: mix(\.rootFrom))
        }

        private init(linear: Double, parabolic: Double, cubic: Double, tangentFrom: Double, rootFrom: Double) {
            self.linear = linear
            self.parabolic = parabolic
            self.cubic = cubic
            self.tangentFrom = tangentFrom
            self.rootFrom = rootFrom
        }

        /// The trackpad drivers' `HIDAccelCurves`, by Tracking speed. The jump in the linear gain
        /// at the last row is in the drivers' own table.
        private static let table: [(index: Double, curve: Curve)] = [
            (0, Curve(linear: 1.00, parabolic: 0, cubic: 0, tangentFrom: 7.4, rootFrom: 21)),
            (0.125, Curve(linear: 0.99, parabolic: 0.50, cubic: 0.08, tangentFrom: 7.3, rootFrom: 20)),
            (0.5, Curve(linear: 0.98, parabolic: 0.66, cubic: 0.10, tangentFrom: 7.2, rootFrom: 19)),
            (0.6875, Curve(linear: 0.96, parabolic: 0.83, cubic: 0.12, tangentFrom: 7.1, rootFrom: 18)),
            (0.875, Curve(linear: 0.94, parabolic: 1.00, cubic: 0.15, tangentFrom: 7.0, rootFrom: 17)),
            (1, Curve(linear: 0.92, parabolic: 1.15, cubic: 0.18, tangentFrom: 7.0, rootFrom: 16)),
            (1.5, Curve(linear: 0.89, parabolic: 1.30, cubic: 0.21, tangentFrom: 7.0, rootFrom: 15)),
            (2, Curve(linear: 0.86, parabolic: 1.45, cubic: 0.24, tangentFrom: 7.0, rootFrom: 14)),
            (2.5, Curve(linear: 0.83, parabolic: 1.66, cubic: 0.28, tangentFrom: 7.0, rootFrom: 13)),
            (3, Curve(linear: 1.00, parabolic: 1.88, cubic: 0.36, tangentFrom: 7.0, rootFrom: 12)),
        ]
    }
}
