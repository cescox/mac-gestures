import CoreGraphics
import Testing

/// The sidebar's gesture icon, checked on the pixel grid at both screen densities. Symmetry and
/// even spacing hold exactly in the diagram, and rounding to pixels can lose either.
@MainActor @Suite struct GestureIconTests {
    private static let tile = CGSize(width: 20, height: 20)

    /// Outside the actor because a test's arguments are gathered before it runs.
    nonisolated private static let cases = OfferedGestures.fingerCounts.flatMap { fingers in
        ([1, 2] as [CGFloat]).map { (fingers: fingers, scale: $0) }
    }

    /// An edge landing on a pixel boundary antialiases differently from one that does not, so dots
    /// whose centres differ by half a pixel are drawn a pixel apart in size.
    @Test(arguments: cases) func everyDotSitsOnThePixelGrid(fingers: Int, scale: CGFloat) {
        for centre in Self.centres(fingers, at: scale) {
            #expect(Self.isWhole(centre.x * scale))
            #expect(Self.isWhole(centre.y * scale))
        }
        #expect(Self.isWhole(GestureIcon.dotWidth(at: scale) * scale / 2))
    }

    @Test(arguments: cases) func theHandIsMirroredAcrossTheFramesCentre(fingers: Int, scale: CGFloat) {
        let centres = Self.centres(fingers, at: scale)
        for centre in centres {
            #expect(centres.contains(CGPoint(x: Self.tile.width - centre.x, y: centre.y)))
        }
    }

    @Test(arguments: cases) func neighboursAlongTheArchAreEvenlySpacedToThePixel(fingers: Int, scale: CGFloat) {
        let arch = Self.arch(of: Self.centres(fingers, at: scale)).sorted { $0.x < $1.x }
        let distances = zip(arch, arch.dropFirst()).map { Self.distance($0, $1) * scale }
        guard let nearest = distances.min(), let furthest = distances.max() else { return }
        #expect(furthest - nearest <= 1)
    }

    /// Neighbours are a whole fingertip apart, so touching dots are what is drawn; rounding may
    /// take a pixel from that and no more.
    @Test(arguments: cases) func noTwoDotsOverlapByMoreThanAPixel(fingers: Int, scale: CGFloat) {
        let centres = Self.centres(fingers, at: scale)
        let apart = GestureIcon.dotWidth(at: scale) - 1 / scale
        for near in centres.indices {
            for far in centres.indices where far > near {
                #expect(Self.distance(centres[near], centres[far]) >= apart)
            }
        }
    }

    @Test(arguments: cases) func everyDotLiesInsideTheTile(fingers: Int, scale: CGFloat) {
        let half = GestureIcon.dotWidth(at: scale) / 2
        for centre in Self.centres(fingers, at: scale) {
            #expect(centre.x - half >= 0 && centre.x + half <= Self.tile.width)
            #expect(centre.y - half >= 0 && centre.y + half <= Self.tile.height)
        }
    }

    // MARK: -

    private static func centres(_ fingers: Int, at scale: CGFloat) -> [CGPoint] {
        GestureIcon.centres(fingers: fingers, in: tile, at: scale)
    }

    private static func isWhole(_ value: CGFloat) -> Bool {
        value == value.rounded()
    }

    private static func distance(_ one: CGPoint, _ other: CGPoint) -> CGFloat {
        let dx = one.x - other.x, dy = one.y - other.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// At five the thumb is the one drawn lowest.
    private static func arch(of centres: [CGPoint]) -> [CGPoint] {
        guard centres.count == 5, let lowest = centres.map(\.y).max() else { return centres }
        return centres.filter { $0.y < lowest }
    }
}
