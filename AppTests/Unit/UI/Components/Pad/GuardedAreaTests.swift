import Foundation
import Recognition
import Testing

/// Where the guarded area is drawn. The drawing restates the guard's shape, and the two must agree.
@Suite @MainActor struct GuardedAreaTests {
    @Test func theGuardIsABandAlongTheBottomAndOneUpEachSide() throws {
        let width: Millimetres = 7
        let glass = CGRect(origin: .zero, size: Pad.Glass.full.size)
        let depth = width.value * glass.width / Pad.reservedProportions.width
        let sideTop = glass.height * (1 - PalmGuard.sideHeight)
        let alongTheSide = glass.height * 0.75

        let area = Pad.GuardedArea.area(of: PalmGuard(width: width), on: .full)

        #expect(area.contains(CGPoint(x: glass.midX, y: glass.maxY - depth + 0.5)))
        #expect(!area.contains(CGPoint(x: glass.midX, y: glass.maxY - depth - 0.5)))
        #expect(area.contains(CGPoint(x: depth - 0.5, y: alongTheSide)))
        #expect(!area.contains(CGPoint(x: depth + 0.5, y: alongTheSide)))
        #expect(area.contains(CGPoint(x: glass.maxX - depth + 0.5, y: alongTheSide)))
        #expect(!area.contains(CGPoint(x: glass.maxX - depth - 0.5, y: alongTheSide)))
        #expect(area.contains(CGPoint(x: 0.5, y: sideTop + 0.5)))
        #expect(!area.contains(CGPoint(x: 0.5, y: sideTop - 0.5)))
        #expect(!area.contains(CGPoint(x: glass.maxX - 0.5, y: sideTop - 0.5)))
        #expect(!area.contains(CGPoint(x: glass.midX, y: glass.midY)))
    }

    @Test func eachSideBandEndsInARound() throws {
        let glass = CGRect(origin: .zero, size: Pad.Glass.full.size)
        let depth = 7 * glass.width / Pad.reservedProportions.width
        let sideTop = glass.height * (1 - PalmGuard.sideHeight)

        let area = Pad.GuardedArea.area(of: PalmGuard(width: 7), on: .full)

        #expect(!area.contains(CGPoint(x: depth - 1, y: sideTop + 1)))
        #expect(!area.contains(CGPoint(x: glass.maxX - depth + 1, y: sideTop + 1)))
        #expect(area.contains(CGPoint(x: 1, y: sideTop + 1)))
        #expect(area.contains(CGPoint(x: glass.maxX - 1, y: sideTop + 1)))
        #expect(area.contains(CGPoint(x: depth - 0.5, y: sideTop + depth + 0.5)))
    }

    @Test func theEdgeRunsFromOneSideOfTheGlassToTheOther() throws {
        let glass = CGRect(origin: .zero, size: Pad.Glass.full.size)
        let sideTop = glass.height * (1 - PalmGuard.sideHeight)

        let edge = Pad.GuardedArea.edge(of: PalmGuard(width: 7), on: .full)

        // Loosely: an arc is flattened to curves in single precision.
        let bounds = edge.boundingRect
        #expect(abs(bounds.minX) < 1e-3 && abs(bounds.maxX - glass.maxX) < 1e-3)
        #expect(abs(bounds.minY - sideTop) < 1e-3)
        let end = try #require(edge.currentPoint)
        #expect(abs(end.x - glass.maxX) < 1e-3 && abs(end.y - sideTop) < 1e-3)
    }

    /// The engine never guards the top edge: a trackpad that meets a keyboard meets it there.
    @Test func nothingLiesAlongTheTopEdge() throws {
        let widest = PalmGuard(width: Millimetres(ThresholdSlider.palmGuardWidth.scale.range.upperBound))

        let area = Pad.GuardedArea.area(of: widest, on: .full)

        #expect(area.boundingRect.minY > 0)
    }

    /// Left out: points near an edge `covers` draws, where the stroke width decides, and the sliver
    /// a side band's rounded end cuts off, which the engine guards and the drawing does not hatch.
    @Test func theDrawnAreaIsWhereTheGuardCovers() {
        let widths = ThresholdSlider.palmGuardWidth.scale.range
        for width in [widths.lowerBound, widths.upperBound] {
            expectDrawnAndJudgedAgree(width: width)
        }
    }

    private func expectDrawnAndJudgedAgree(width: Double) {
        let palmGuard = PalmGuard(width: Millimetres(width))
        let glass = CGRect(origin: .zero, size: Pad.Glass.full.size)
        let reserved = Pad.reservedProportions
        let sideTop = glass.height * (1 - PalmGuard.sideHeight)
        let sideDepth = width / reserved.width * glass.width
        let area = Pad.GuardedArea.area(of: palmGuard, on: .full)

        func covers(_ point: CGPoint) -> Bool {
            palmGuard.covers(
                Position(
                    x: point.x / glass.width * reserved.width,
                    y: (1 - point.y / glass.height) * reserved.height),
                on: reserved)
        }

        let reach: CGFloat = 0.5
        let nudges = [
            CGVector(dx: reach, dy: 0), CGVector(dx: -reach, dy: 0),
            CGVector(dx: 0, dy: reach), CGVector(dx: 0, dy: -reach),
        ]
        for x in stride(from: reach, to: glass.width, by: 1) {
            for y in stride(from: reach, to: glass.height, by: 1) {
                let point = CGPoint(x: x, y: y)
                let guarded = covers(point)
                let nearAnEdge = nudges.contains {
                    covers(CGPoint(x: x + $0.dx, y: y + $0.dy)) != guarded
                }
                guard !nearAnEdge, area.contains(point) != guarded else { continue }
                let inARoundedEnd = guarded && y - sideTop < sideDepth
                #expect(inARoundedEnd, "Drawn and judged disagree at \(point), \(width) mm")
            }
        }
    }
}
