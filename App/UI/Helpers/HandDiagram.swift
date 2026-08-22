import CoreGraphics

/// Where a gesture's fingertips sit, for anything that draws one. A diagram of a gesture, never a
/// picture of a hand: evenly spaced, a symmetric arch, the thumb centred. It has no size; how a
/// fingertip is drawn is the caller's.
struct HandDiagram {
    let fingers: Int

    /// Where each fingertip sits from the hand's own centre, on a scale where the widest hand spans
    /// 1, so the counts stay in proportion. `dx` is rightward, `dy` upward. One scale serves both
    /// axes: a caller multiplies by how wide it wants the widest hand and adds its own centre.
    var fingertips: [CGVector] {
        let across = Self.inTheArch(of: fingers)
        var hand = (0..<across).map { finger in
            CGVector(dx: Double(finger), dy: -Self.arch * Self.fromApex(finger, of: across))
        }
        if across < fingers {
            hand.insert(CGVector(dx: Double(across - 1) / 2, dy: -Self.thumbDrop), at: 0)
        }
        let right = Self.centre(hand.map(\.dx)), up = Self.centre(hand.map(\.dy))
        return hand.map { CGVector(dx: ($0.dx - right) * Self.gap, dy: ($0.dy - up) * Self.gap) }
    }

    /// The distance between two neighbouring fingertips, on the scale `fingertips` answers in.
    static let gap = 1 / Double(gaps(of: mostFingers))

    // MARK: - The shape, in gaps between fingertips

    /// How far the outermost fingertips of the arch sit below its apex. Shallow: a deep arch reads
    /// as a claw, and it only has to stop three fingertips reading as three dots in a row.
    private static let arch = 0.576

    /// How far beneath the arch's apex the thumb hangs: far enough to read as a thumb, near enough
    /// to read as the same hand. It is the whole of what separates five dots in a row from a hand.
    private static let thumbDrop = 2.239

    /// The most fingertips a hand puts on the glass.
    private static let mostFingers = 5

    /// How many fingertips stand in the arch: four at five fingers too, as the fifth is the thumb.
    private static func inTheArch(of fingers: Int) -> Int {
        fingers >= mostFingers ? fingers - 1 : fingers
    }

    /// How many gaps wide a hand is: the thumb adds none.
    private static func gaps(of fingers: Int) -> Int { max(1, inTheArch(of: fingers) - 1) }

    /// How far a fingertip of the arch stands from the apex, 0 in the middle and 1 at either end.
    /// Squared, so the arch is a parabola and a four-wide arch's middle pair land at the same
    /// height.
    private static func fromApex(_ finger: Int, of across: Int) -> Double {
        guard across > 1 else { return 0 }
        let half = Double(across - 1) / 2
        let offset = (Double(finger) - half) / half
        return offset * offset
    }

    /// The middle of a set of coordinates, what `fingertips` measures from on both axes.
    private static func centre(_ values: [CGFloat]) -> CGFloat {
        ((values.min() ?? 0) + (values.max() ?? 0)) / 2
    }
}
