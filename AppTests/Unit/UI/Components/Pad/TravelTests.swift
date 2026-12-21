import Foundation
import Testing
import struct Recognition.Point

@Suite @MainActor struct TravelTests {
    /// The tail's length is `speed` and the position is `along`; the tail can never disagree with
    /// the motion only if one is the derivative of the other.
    @Test func theTailIsTheSlopeOfTheSlide() {
        let step = 1e-4, along = Pad.Travel.along
        for time in stride(from: 0.01, through: 0.99, by: 0.01) {
            let slope = (along(time + step) - along(time - step)) / (2 * step)
            let peakSlope = (along(0.5 + step) - along(0.5 - step)) / (2 * step)
            #expect(abs(slope / peakSlope - Pad.Travel.speed(time)) < 1e-3)
        }
    }

    @Test func theSlideRunsFromStartToEndWithoutReversing() {
        #expect(Pad.Travel.along(0) == 0)
        #expect(abs(Pad.Travel.along(1) - 1) < 1e-12)
        for time in stride(from: 0.0, through: 1.0, by: 0.01) {
            #expect(Pad.Travel.speed(time) >= 0)
        }
    }

    // MARK: - Routes

    private static let glass = Pad.Glass.demonstration

    @Test func aLineRunsStraightFromItsStartToTheDot() {
        let start = Point(x: 0.2, y: 0.4), to = Point(x: 0.6, y: 0.7)
        let route = Pad.Travel.Route.line(from: start)
        let (a, b) = (Self.glass.place(start), Self.glass.place(to))

        #expect(Self.near(route.point(0, to: to, on: Self.glass), a))
        #expect(Self.near(route.point(1, to: to, on: Self.glass), b))
        #expect(Self.near(route.point(0.5, to: to, on: Self.glass), CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)))
        #expect(abs(route.length(to: to, on: Self.glass) - hypot(b.x - a.x, b.y - a.y)) < 1e-9)
    }

    /// Round in points, though a share of the glass is longer across than up: the centre sits off
    /// the dot on both axes here, which a loop worked out in shares would draw as an ellipse.
    @Test func aLoopGoesOnceRoundACircleAndEndsWhereItStarted() {
        let to = Point(x: 0.4, y: 0.4), around = Point(x: 0.5, y: 0.5)
        let route = Pad.Travel.Route.loop(around: around)
        let (start, centre) = (Self.glass.place(to), Self.glass.place(around))
        let radius = hypot(start.x - centre.x, start.y - centre.y)

        #expect(Self.near(route.point(0, to: to, on: Self.glass), start))
        #expect(Self.near(route.point(1, to: to, on: Self.glass), start))
        #expect(Self.near(route.point(0.5, to: to, on: Self.glass), CGPoint(x: 2 * centre.x - start.x, y: 2 * centre.y - start.y)))
        for progress in stride(from: 0.0, through: 1.0, by: 0.05) {
            let point = route.point(progress, to: to, on: Self.glass)
            #expect(abs(hypot(point.x - centre.x, point.y - centre.y) - radius) < 1e-9)
        }
        #expect(abs(route.length(to: to, on: Self.glass) - 2 * .pi * radius) < 1e-9)
    }

    private static func near(_ a: CGPoint, _ b: CGPoint) -> Bool {
        abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9
    }
}
