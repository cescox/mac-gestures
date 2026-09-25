import CoreGraphics
import Testing

/// The hand diagram, checked as a shape rather than as a set of numbers. Counts come from
/// `OfferedGestures.fingerCounts`, so a newly offered count is checked the day it is offered.
@Suite struct HandDiagramTests {
    private static let spacing: CGFloat = 10
    private static let thumbDrop: CGFloat = 25

    /// Stated along the arch, because that is the distance the eye reads.
    @Test(arguments: OfferedGestures.fingerCounts) func neighboursAlongTheArchAreOneSpacingApart(fingers: Int) {
        let arch = Self.arch(of: Self.fingertips(of: fingers)).sorted { $0.dx < $1.dx }
        for (inner, outer) in zip(arch, arch.dropFirst()) {
            #expect(abs(Self.distance(inner, outer) - Self.spacing) < Self.tolerance)
        }
    }

    /// The apex is the level middle pair, so the drop is the distance seen between the thumb and
    /// the fingers above it.
    @Test func theThumbHangsTheGivenDropBelowTheApex() {
        let tips = Self.fingertips(of: 5)
        let apex = tips.map(\.dy).max() ?? 0
        let thumb = tips.min { $0.dy < $1.dy } ?? .zero
        #expect(abs(thumb.dx) < Self.tolerance)
        #expect(abs((apex - thumb.dy) - Self.thumbDrop) < Self.tolerance)
    }

    /// Stated over the whole set, so it says nothing about the order `fingertips` answers in.
    @Test(arguments: OfferedGestures.fingerCounts) func everyFingertipIsMirroredAcrossTheCentre(fingers: Int) {
        let tips = Self.fingertips(of: fingers)
        for tip in tips {
            #expect(tips.contains { Self.distance($0, CGVector(dx: -tip.dx, dy: tip.dy)) < Self.tolerance })
        }
    }

    /// Structural, and weaker than the claims above on purpose: it fails only when the centring
    /// goes away, for instance a hand anchored by one fingertip at a fixed height.
    @Test(arguments: OfferedGestures.fingerCounts) func aHandIsCentredOnItsOwnExtent(fingers: Int) {
        let tips = Self.fingertips(of: fingers)
        #expect(abs(Self.centre(of: tips.map(\.dx))) < Self.tolerance)
        #expect(abs(Self.centre(of: tips.map(\.dy))) < Self.tolerance)
    }

    // MARK: -

    private static let tolerance = 1e-9

    private static func fingertips(of fingers: Int) -> [CGVector] {
        HandDiagram.fingertips(of: fingers, spacing: spacing, thumbDrop: thumbDrop)
    }

    /// At five fingers the thumb is the one that hangs lowest.
    private static func arch(of tips: [CGVector]) -> [CGVector] {
        guard tips.count == 5, let lowest = tips.map(\.dy).min() else { return tips }
        return tips.filter { $0.dy > lowest + tolerance }
    }

    private static func distance(_ one: CGVector, _ other: CGVector) -> Double {
        let dx = one.dx - other.dx, dy = one.dy - other.dy
        return (dx * dx + dy * dy).squareRoot()
    }

    private static func centre(of values: [CGFloat]) -> CGFloat {
        ((values.min() ?? 0) + (values.max() ?? 0)) / 2
    }
}
