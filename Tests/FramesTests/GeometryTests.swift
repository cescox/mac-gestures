import Foundation
import Testing
import Frames

@Suite struct GeometryTests {
    /// Every millimetre threshold downstream is measured through this conversion, and a wrong size
    /// is wrong silently.
    @Test func aSizeConvertsPointsAtSeventyTwoDpiToMillimetres() {
        let size = Size(pointsWide: 72, pointsHigh: 36)

        #expect(abs(size.width - 25.4) < 1e-9)
        #expect(abs(size.height - 12.7) < 1e-9)
    }

    /// The trap the whole type exists for: positions are normalised per axis, so the same numeric
    /// difference is a longer journey across the width than up the height.
    @Test func theSameNormalisedDifferenceIsAFurtherDistanceAcrossTheWiderAxis() {
        let size = Size(millimetresWide: 156, high: 78)
        let origin = Point(x: 0.5, y: 0.5)

        let across = size.millimetres(from: origin, to: Point(x: 0.55, y: 0.5))
        let up = size.millimetres(from: origin, to: Point(x: 0.5, y: 0.55))

        #expect(abs(across.value - 7.8) < 1e-9)
        #expect(abs(up.value - 3.9) < 1e-9)
    }

    @Test func aDistanceIsMeasuredTheSameInEitherDirection() {
        let size = Size(millimetresWide: 157, high: 97)
        let a = Point(x: 0.2, y: 0.3)
        let b = Point(x: 0.7, y: 0.9)

        #expect(size.millimetres(from: a, to: b) == size.millimetres(from: b, to: a))
    }

    @Test func aContactThatHasNotMovedHasTravelledNothing() {
        let size = Size(millimetresWide: 157, high: 97)
        let point = Point(x: 0.4, y: 0.6)

        #expect(size.millimetres(from: point, to: point) == 0)
    }
}
