import CoreGraphics
import Testing

/// The hand diagram, checked as a shape rather than as a set of numbers. Counts come from
/// `OfferedGestures.fingerCounts`, so a newly offered count is checked the day it is offered.
@Suite struct HandDiagramTests {
    /// No two fingertips are closer than `gap`, the unit a caller sizes its dot against, so dots
    /// cannot collide at any offered count or scale. Four and five fingers meet the bound exactly.
    @Test(arguments: OfferedGestures.fingerCounts) func noTwoFingertipsAreCloserThanAGap(fingers: Int) {
        let tips = HandDiagram(fingers: fingers).fingertips
        for near in tips.indices {
            for far in tips.indices where far > near {
                #expect(Self.distance(tips[near], tips[far]) >= HandDiagram.gap - Self.tolerance)
            }
        }
    }

    /// Stated over the whole set, so it says nothing about the order `fingertips` answers in.
    @Test(arguments: OfferedGestures.fingerCounts) func everyFingertipIsMirroredAcrossTheCentre(fingers: Int) {
        let tips = HandDiagram(fingers: fingers).fingertips
        for tip in tips {
            #expect(tips.contains { Self.distance($0, CGVector(dx: -tip.dx, dy: tip.dy)) < Self.tolerance })
        }
    }

    /// Structural, and weaker than the claims above on purpose: it fails only when the centring
    /// goes away, for instance a hand anchored by one fingertip at a fixed height.
    @Test(arguments: OfferedGestures.fingerCounts) func aHandIsCentredOnItsOwnExtent(fingers: Int) {
        let tips = HandDiagram(fingers: fingers).fingertips
        #expect(abs(Self.centre(of: tips.map(\.dx))) < Self.tolerance)
        #expect(abs(Self.centre(of: tips.map(\.dy))) < Self.tolerance)
    }

    // MARK: -

    /// Wide enough for the arithmetic, and far narrower than anything an eye grades.
    private static let tolerance = 1e-12

    private static func distance(_ one: CGVector, _ other: CGVector) -> Double {
        let dx = one.dx - other.dx, dy = one.dy - other.dy
        return (dx * dx + dy * dy).squareRoot()
    }

    private static func centre(of values: [CGFloat]) -> CGFloat {
        ((values.min() ?? 0) + (values.max() ?? 0)) / 2
    }
}
