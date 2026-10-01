import Foundation
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Direction
import enum Recognition.Gesture
import struct Recognition.Point

/// One gesture performed as a loop of beats: what the pad shows at each, and how long it then
/// holds still. A pure value; how a landing or a tap looks is the pad's. Keep the stillness after
/// a tap three times the stillness before: equal pauses read as a metronome. Not `private`: its
/// rhythm answers to a threshold the engine owns, checkable only from outside both.
struct Demo {
    let performing: Gesture?
    let multiTapInterval: TimeInterval
    let stage: Pad.Stage

    struct Beat: Equatable {
        let dots: [Pad.Dot]
        let then: TimeInterval
    }

    private static let settling: TimeInterval = 0.35
    private static let holding: TimeInterval = 1.15
    private static let swipeSettling: TimeInterval = 0.20
    private static let swipePressing: TimeInterval = 0.20
    private static let swipeHolding: TimeInterval = 0.20
    private static let clickPressing: TimeInterval = 0.5
    private static let resting: TimeInterval = 0.93

    /// From one tap's start to the next. Derived from `multiTapInterval`, never macOS's own number:
    /// a rhythm the recogniser would refuse teaches a gesture that does not work. The fraction
    /// keeps it clear of the boundary.
    private var interval: TimeInterval { multiTapInterval * 0.8 }

    var loops: Bool { performing != nil }

    /// One whole loop, from the fingers arriving to the empty pad before the next. The landing
    /// leads, so `firstPass(from:)` can drop it under a hand that is already there.
    var performance: [Beat] {
        switch performing {
        case nil:
            [Beat(dots: fingers(at: stage.hand), then: stage.arrival)]
        case .click:
            click
        case let .taps(_, count):
            taps(count)
        case let .swipe(_, direction):
            swipe(direction)
        }
    }

    private func taps(_ count: Int) -> [Beat] {
        let hand = stage.hand
        return [
            Beat(dots: fingers(at: hand), then: stage.arrival),
            Beat(dots: fingers(at: hand), then: Self.settling),
        ]
            + (0 ..< count).map {
                Beat(
                    dots: fingers(at: hand, acknowledging: $0),
                    then: $0 == count - 1 ? Self.holding : interval)
            }
            + leaving
    }

    /// The fingers land, settle, press, are released with one ring, stay, and leave.
    private var click: [Beat] {
        let hand = stage.hand
        return [
            Beat(dots: fingers(at: hand), then: stage.arrival),
            Beat(dots: fingers(at: hand), then: Self.settling),
            Beat(dots: fingers(at: hand, pressed: true), then: stage.press + Self.clickPressing),
            Beat(dots: fingers(at: hand, acknowledging: 0), then: Self.holding),
        ] + leaving
    }

    /// The fingers land half a travel back, press, travel, are released, stay, and leave. No ring.
    private func swipe(_ direction: Direction) -> [Beat] {
        let landed = hand(moved: direction, by: -0.5)
        let arrived = hand(moved: direction, by: 0.5)
        return [
            Beat(dots: fingers(direction, at: landed), then: stage.arrival),
            Beat(dots: fingers(direction, at: landed), then: Self.swipeSettling),
            Beat(
                dots: fingers(direction, at: landed, pressed: true),
                then: stage.press + Self.swipePressing),
            Beat(
                dots: fingers(direction, at: arrived, pressed: true, from: landed),
                then: stage.travel),
            Beat(
                dots: fingers(direction, at: arrived, from: landed),
                then: stage.press + Self.swipeHolding),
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
        guard Self.isPlaced(shown, as: performance[0].dots) else {
            return [Beat(dots: [], then: stage.departure)] + performance
        }
        return Array(performance.dropFirst())
    }

    /// Whether the dots shown are the fingers as they land, but for the tap they acknowledge.
    private static func isPlaced(_ shown: [Pad.Dot], as landing: [Pad.Dot]) -> Bool {
        shown.map { dot in
            var dot = dot
            dot.acknowledging = nil
            return dot
        } == landing
    }

    private func fingers(
        _ landing: Direction? = nil, at positions: [Point], acknowledging tap: Int? = nil,
        pressed: Bool = false, from: [Point]? = nil
    ) -> [Pad.Dot] {
        positions.enumerated().map {
            Pad.Dot(
                id: Finger(landedFor: landing, index: $0.offset), at: $0.element,
                acknowledging: tap, pressed: pressed, from: from?[$0.offset])
        }
    }

    /// What the script calls one of its dots. The landing is part of the name: a dot handed over
    /// under the name of one still fading out is that dot brought back, not a new landing.
    private struct Finger: Hashable {
        let landedFor: Direction?
        let index: Int
    }

    private func hand(moved direction: Direction, by share: Double) -> [Point] {
        stage.hand.map { finger in
            switch direction {
            case .left: Point(x: finger.x - stage.reach.across * share, y: finger.y)
            case .right: Point(x: finger.x + stage.reach.across * share, y: finger.y)
            case .up: Point(x: finger.x, y: finger.y + stage.reach.up * share)
            case .down: Point(x: finger.x, y: finger.y - stage.reach.up * share)
            }
        }
    }
}
