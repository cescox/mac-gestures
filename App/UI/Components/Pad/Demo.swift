import Foundation
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Direction
import struct Recognition.Gesture
import struct Recognition.Point

/// One gesture performed as a loop of beats: what the pad shows at each, and how long it then
/// holds still. A pure value; how a landing or a tap looks is the pad's. Keep the stillness after
/// a tap three times the stillness before: equal pauses read as a metronome. Not `private`: its
/// rhythm answers to a threshold the engine owns, checkable only from outside both.
struct Demo {
    let performing: Gesture?
    let multiTapInterval: TimeInterval
    let stage: Stage

    /// What a script needs of the pad: where the hand sits, how far a swipe carries it, and
    /// timings.
    struct Stage {
        let fingertips: [Point]
        /// How far a travel carries a dot along each axis; a `Point` is a share of an axis.
        let reach: Reach
        let arrival: TimeInterval
        let departure: TimeInterval
        let press: TimeInterval
        let travel: TimeInterval
        let lap: TimeInterval

        struct Reach {
            let across: Double
            let up: Double
        }
    }

    struct Beat: Equatable {
        let dots: [Pad.Dot]
        let then: TimeInterval
        var strikes = false
    }

    private static let settling: TimeInterval = 0.35
    private static let holding: TimeInterval = 1.15
    private static let swipeSettling: TimeInterval = 0.20
    private static let swipePressing: TimeInterval = 0.20
    private static let swipeHolding: TimeInterval = 0.20
    private static let clickPressing: TimeInterval = 0.5
    private static let resting: TimeInterval = 0.93
    /// A drag's circle, its radius as a share of a swipe's reach: as wide as a swipe goes, so it
    /// stays inside the swipes' own span on both axes.
    private static let loopRadius = 0.5

    /// From one tap's start to the next. Derived from `multiTapInterval`, never from macOS's own
    /// number, so the demonstrated rhythm stays inside what the recogniser accepts.
    private var interval: TimeInterval { multiTapInterval * 0.8 }

    var loops: Bool { performing != nil }

    /// One whole loop, from the fingers arriving to the empty pad before the next. The landing
    /// leads, so `firstPass(from:)` can drop it under a hand that is already there.
    var performance: [Beat] {
        switch performing?.kind {
        case nil:
            [Beat(dots: fingers(at: stage.fingertips), then: stage.arrival)]
        case .move:
            drag
        case .click:
            click
        case let .tap(count):
            taps(count)
        case let .swipe(direction):
            swipe(direction)
        }
    }

    private func taps(_ count: Int) -> [Beat] {
        let fingertips = stage.fingertips
        return [
            Beat(dots: fingers(at: fingertips), then: stage.arrival),
            Beat(dots: fingers(at: fingertips), then: Self.settling),
        ]
            + (0 ..< count).map {
                Beat(
                    dots: fingers(at: fingertips),
                    then: $0 == count - 1 ? Self.holding : interval, strikes: true)
            }
            + leaving
    }

    /// The fingers land, settle, press, are released with one ring, stay, and leave.
    private var click: [Beat] {
        let fingertips = stage.fingertips
        return [
            Beat(dots: fingers(at: fingertips), then: stage.arrival),
            Beat(dots: fingers(at: fingertips), then: Self.settling),
            Beat(dots: fingers(at: fingertips, pressed: true), then: stage.press + Self.clickPressing),
            Beat(dots: fingers(at: fingertips), then: Self.holding, strikes: true),
        ] + leaving
    }

    /// The fingers land half a travel back, press, travel, are released, stay, and leave. No ring.
    private func swipe(_ direction: Direction) -> [Beat] {
        let landed = hand(moved: direction, by: -0.5)
        let arrived = hand(moved: direction, by: 0.5)
        let straight = landed.map { Pad.Travel.Route.line(from: $0) }
        return [
            Beat(dots: fingers(direction, at: landed), then: stage.arrival),
            Beat(dots: fingers(direction, at: landed), then: Self.swipeSettling),
            Beat(
                dots: fingers(direction, at: landed, pressed: true),
                then: stage.press + Self.swipePressing),
            Beat(
                dots: fingers(direction, at: arrived, pressed: true, routes: straight),
                then: stage.travel),
            Beat(
                dots: fingers(direction, at: arrived, routes: straight),
                then: stage.press + Self.swipeHolding),
        ] + leaving
    }

    /// The fingers land, press, go once round a circle about the resting hand, are released where
    /// they pressed, and leave. Pressed the whole way and no ring: a drag acts while it moves, in
    /// every direction, not when it ends.
    private var drag: [Beat] {
        let landed = hand(across: -Self.loopRadius, up: 0)
        let round = stage.fingertips.map { Pad.Travel.Route.loop(around: $0) }
        return [
            Beat(dots: fingers(at: landed), then: stage.arrival),
            Beat(dots: fingers(at: landed), then: Self.swipeSettling),
            Beat(dots: fingers(at: landed, pressed: true), then: stage.press + Self.swipePressing),
            Beat(dots: fingers(at: landed, pressed: true, routes: round), then: stage.lap),
            Beat(dots: fingers(at: landed), then: stage.press + Self.swipeHolding),
        ] + leaving
    }

    private var leaving: [Beat] {
        [Beat(dots: [], then: stage.departure), Beat(dots: [], then: Self.resting)]
    }

    /// The beats to play before the loop proper, given what the pad shows now. A hand already up
    /// stays up only if it is at the landing; moved from anywhere else it would read as neither a
    /// lift nor a landing, so it leaves first.
    func firstPass(from shown: [Pad.Dot]) -> [Beat] {
        guard !shown.isEmpty else { return performance }
        guard shown == performance[0].dots else {
            return [Beat(dots: [], then: stage.departure)] + performance
        }
        return Array(performance.dropFirst())
    }

    private func fingers(
        _ landing: Direction? = nil, at positions: [Point], pressed: Bool = false,
        routes: [Pad.Travel.Route]? = nil
    ) -> [Pad.Dot] {
        positions.enumerated().map {
            Pad.Dot(
                id: Finger(landedFor: landing, index: $0.offset), at: $0.element,
                pressed: pressed, route: routes?[$0.offset])
        }
    }

    /// What the script calls one of its dots. The landing is part of the name: a dot handed over
    /// under the name of one still fading out is that dot brought back, not a new landing.
    private struct Finger: Hashable {
        let landedFor: Direction?
        let index: Int
    }

    private func hand(moved direction: Direction, by share: Double) -> [Point] {
        switch direction {
        case .left: hand(across: -share, up: 0)
        case .right: hand(across: share, up: 0)
        case .up: hand(across: 0, up: share)
        case .down: hand(across: 0, up: -share)
        }
    }

    /// The hand moved by a share of the reach along each axis.
    private func hand(across: Double, up: Double) -> [Point] {
        stage.fingertips.map { finger in
            Point(x: finger.x + stage.reach.across * across, y: finger.y + stage.reach.up * up)
        }
    }
}
