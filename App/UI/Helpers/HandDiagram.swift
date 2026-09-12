import CoreGraphics

/// Where a gesture's fingertips sit, for anything that draws one: the pads, the status icon and
/// the sidebar's icons.
///
/// A diagram, never a picture of a hand: neighbouring fingertips are one distance apart along a
/// symmetric arch, with the thumb centred beneath. It owns the shape and no length: spacing and
/// thumb drop are the caller's, as how far a thumb must hang to read as one depends on how much
/// of the spacing the caller's marks fill.
enum HandDiagram {
    /// Where each fingertip sits from the hand's own centre, in the unit `spacing` and `thumbDrop`
    /// are given in; `dx` is rightward, `dy` upward. `spacing` is measured along the arch, so every
    /// neighbouring pair is equally far apart. `thumbDrop` is read only for a fifth fingertip.
    static func fingertips(of fingers: Int, spacing: CGFloat, thumbDrop: CGFloat) -> [CGVector] {
        let across = inTheArch(of: fingers)
        let middle = Double(across - 1) / 2
        // The apex is the middle fingertip of an odd arch and the middle pair of an even one, which
        // keeps a four-wide arch's middle pair level. Each step out goes `arch` down, `reach`
        // across.
        let apexHalf = across.isMultiple(of: 2) ? 0.5 : 0
        var hand = (0..<across).map { finger in
            let fromMiddle = abs(Double(finger) - middle)
            let out = across.isMultiple(of: 2) ? fromMiddle - 0.5 : fromMiddle
            let standsOut = (apexHalf + out * reach) * spacing
            return CGVector(
                dx: Double(finger) < middle ? -standsOut : standsOut,
                dy: -arch * out * spacing)
        }
        if across < fingers {
            hand.insert(CGVector(dx: 0, dy: -thumbDrop), at: 0)
        }
        let right = centre(hand.map(\.dx)), up = centre(hand.map(\.dy))
        return hand.map { CGVector(dx: $0.dx - right, dy: $0.dy - up) }
    }

    // MARK: - The shape, in spacings

    /// How far each fingertip of the arch sits below its inner neighbour, as a fraction of the
    /// spacing. Deep enough to read as a hand at sidebar size, where a flat row stops doing so.
    private static let arch = 0.4

    /// How far across a fingertip stands from its inner neighbour: what is left of a spacing.
    private static let reach = (1 - arch * arch).squareRoot()

    /// The most fingertips a hand puts on the glass.
    private static let mostFingers = 5

    /// How many fingertips stand in the arch: four at five fingers too, as the fifth is the thumb.
    private static func inTheArch(of fingers: Int) -> Int {
        fingers >= mostFingers ? fingers - 1 : fingers
    }

    /// The middle of a set of coordinates, what `fingertips` measures from on both axes.
    private static func centre(_ values: [CGFloat]) -> CGFloat {
        ((values.min() ?? 0) + (values.max() ?? 0)) / 2
    }
}
