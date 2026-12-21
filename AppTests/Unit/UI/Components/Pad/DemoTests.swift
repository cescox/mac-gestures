import Foundation
import Testing
import enum Recognition.Direction
import struct Recognition.Gesture
import struct Recognition.Point

/// The Demo pad's script, read off the beats it performs. The rhythm answers to a threshold the
/// recogniser owns, and only a test in the app target can see both.
@Suite struct DemoTests {
    /// A Demo pad cannot teach a gesture the engine refuses, and nothing on screen would say so.
    /// The gap is read from the beat a tap opens, so it is the rhythm a person sees that is
    /// checked.
    @Test(arguments: 2...OfferedGestures.tapCounts.upperBound) func everyPerformedRhythmIsOneTheEngineAccepts(taps: Int) {
        let demo = Self.demo(.tap(fingers: 3, count: taps))

        let struck = Self.taps(in: demo.performance)

        // Asserted, so a script that stopped tapping could not pass this by having no gaps left.
        #expect(struck.count == taps)
        // Every tap but the last opens the wait for the next one; the last opens the stillness the
        // performance ends on.
        for beat in struck.dropLast() {
            #expect(beat.then < RecognitionSettings().multiTapInterval)
        }
    }

    /// `DemoPad` cannot reach a monitor, so a caller hands it the user's own interval.
    @Test func theRhythmScalesWithTheGivenInterval() {
        let doubled = Self.demo(
            .tap(fingers: 3, count: 2), multiTapInterval: RecognitionSettings().multiTapInterval * 2)

        let first = Self.taps(in: doubled.performance).first

        #expect(first?.then ?? 0 > RecognitionSettings().multiTapInterval)
    }

    /// What lets a change of row keep a hand that is already up: the first pass drops the opening
    /// beat, which is only the settling if the landing is what was dropped.
    @Test func theHandLandsFirstAndLeavesAfterEveryTap() {
        let demo = Self.demo(.tap(fingers: 5, count: OfferedGestures.tapCounts.upperBound))

        let beats = demo.performance

        #expect(beats.first?.dots.count == 5)
        #expect(beats.first?.strikes == false)
        #expect(beats.indices.filter { beats[$0].dots.isEmpty == false && ($0 == 0 || beats[$0 - 1].dots.isEmpty) } == [0])
        #expect(beats.lastIndex { $0.dots.isEmpty } ?? -1 > beats.lastIndex(where: \.strikes) ?? 0)
    }

    @Test func theStillnessAfterTheTapOutlastsTheOneBeforeIt() {
        let demo = Self.demo(.tap(fingers: 3, count: 1))

        let settling = demo.performance[1]
        let holding = Self.taps(in: demo.performance).last

        #expect(settling.dots == demo.performance[0].dots)
        #expect((holding?.then ?? 0) >= settling.then * 3)
    }

    // MARK: - A click

    @Test func aClickLandsAsATapDoesAndNeverMoves() {
        let click = Self.demo(.click(fingers: 3))
        let tap = Self.demo(.tap(fingers: 3, count: 1))
        let beats = click.performance

        #expect(beats[0].dots == tap.performance[0].dots)
        #expect(beats[1].dots == beats[0].dots)
        #expect(beats.allSatisfy { $0.dots.allSatisfy { $0.from == nil } })
    }

    @Test func aClickIsHeldPressedAndRingsOnceAtTheRelease() {
        let beats = Self.demo(.click(fingers: 3)).performance

        let pressed = beats.firstIndex { !$0.dots.isEmpty && $0.dots.allSatisfy(\.pressed) }!
        let released = beats[pressed + 1]

        #expect(beats[..<pressed].allSatisfy { !$0.strikes && $0.dots.allSatisfy { !$0.pressed } })
        #expect(!beats[pressed].strikes)
        #expect(released.strikes && released.dots.allSatisfy { !$0.pressed })
        #expect(released.then > beats[pressed].then)
        #expect(Self.taps(in: beats).count == 1)
    }

    // MARK: - A swipe

    /// A ring means a tap, never a gesture firing, so no beat of a swipe strikes one.
    @Test func aSwipeAcknowledgesNoTap() {
        let swipe = Self.demo(.swipe(fingers: 3, .left))

        #expect(swipe.performance.allSatisfy { !$0.strikes })
    }

    /// Written the way a tap's landing is, so `firstPass(from:)` drops one as it drops the other.
    @Test func aSwipeLandsFirstThenSettles() {
        let swipe = Self.demo(.swipe(fingers: 3, .left))
        let beats = swipe.performance

        #expect(beats[0].then == Self.stage.arrival)
        #expect(beats[0].dots.allSatisfy { !$0.pressed && $0.from == nil })
        #expect(beats[1].dots == beats[0].dots)
    }

    @Test func theFingersPressThenTravelThenRelease() {
        let swipe = Self.demo(.swipe(fingers: 3, .right))
        let beats = swipe.performance

        let travelling = beats.firstIndex { Self.isTravelling($0) }!
        let before = beats[travelling - 1], travel = beats[travelling], after = beats[travelling + 1]

        #expect(before.dots.allSatisfy { $0.pressed && $0.from == nil })
        #expect(before.dots.map(\.at) == travel.dots.map { $0.from! })
        #expect(travel.dots.allSatisfy { $0.pressed })
        #expect(travel.then >= Self.stage.travel)
        #expect(after.dots.map(\.at) == travel.dots.map(\.at))
        #expect(after.dots.allSatisfy { !$0.pressed })
    }

    @Test(arguments: Direction.allCases) func aSwipeTravelsTheRowsWay(direction: Direction) {
        let swipe = Self.demo(.swipe(fingers: 3, direction))

        let travel = swipe.performance.first { Self.isTravelling($0) }!
        let moved = travel.dots.map { (dx: $0.at.x - $0.from!.x, dy: $0.at.y - $0.from!.y) }

        let reach = Self.stage.reach
        let expected: (dx: Double, dy: Double) = switch direction {
        case .left: (-reach.across, 0)
        case .right: (reach.across, 0)
        case .up: (0, reach.up)
        case .down: (0, -reach.up)
        }
        for finger in moved {
            #expect(abs(finger.dx - expected.dx) < 1e-9 && abs(finger.dy - expected.dy) < 1e-9)
        }
    }

    @Test func aSwipeIsCentredOnTheHand() {
        let swipe = Self.demo(.swipe(fingers: 3, .right))
        let fingertips = Self.stage.fingertips

        let travel = swipe.performance.first { Self.isTravelling($0) }!

        for (finger, dot) in travel.dots.enumerated() {
            #expect(abs(dot.from!.x - (fingertips[finger].x - Self.stage.reach.across / 2)) < 1e-9)
            #expect(abs(dot.at.x - (fingertips[finger].x + Self.stage.reach.across / 2)) < 1e-9)
        }
    }

    @Test func aHandLeftAtTheFarEndLeavesBeforeATap() {
        let swipe = Self.demo(.swipe(fingers: 3, .left))
        let tap = Self.demo(.tap(fingers: 3, count: 1))
        let arrived = swipe.performance.first { Self.isTravelling($0) }!.dots

        #expect(Self.leavesFirst(tap.firstPass(from: arrived)))
        #expect(Self.leavesFirst(swipe.firstPass(from: tap.performance[0].dots)))
    }

    /// A centred travel ends exactly where the opposite swipe lands; a hand kept there would slide
    /// straight back with no lift between.
    @Test func aHandThatTravelledLeavesBeforeTheOppositeSwipe() {
        let up = Self.demo(.swipe(fingers: 3, .up))
        let down = Self.demo(.swipe(fingers: 3, .down))
        let arrived = up.performance.first { Self.isTravelling($0) }!.dots
        let released = up.performance[up.performance.firstIndex { Self.isTravelling($0) }! + 1].dots

        #expect(released.map(\.at) == down.performance[0].dots.map(\.at))
        #expect(Self.leavesFirst(down.firstPass(from: arrived)))
        #expect(Self.leavesFirst(down.firstPass(from: released)))
    }

    // MARK: - Middle Drag

    /// Held down once round a circle, which no swipe does, and released where it pressed, so it
    /// reads as a drag in every direction rather than a swipe that fired.
    @Test func aDragIsHeldDownOnceRoundAndRingsNothing() {
        let beats = Self.demo(.move(fingers: 3)).performance

        let travelling = beats.indices.filter { Self.isTravelling(beats[$0]) }
        #expect(travelling.count == 1)
        let lap = travelling[0]
        let before = beats[lap - 1], after = beats[lap + 1]

        #expect(beats.allSatisfy { !$0.strikes })
        #expect(beats[lap].dots.allSatisfy { $0.pressed && $0.around != nil })
        #expect(beats[lap].then >= Self.stage.lap)
        #expect(before.dots.allSatisfy { $0.pressed && $0.route == nil })
        #expect(before.dots.map(\.at) == beats[lap].dots.map(\.at))
        #expect(after.dots.map(\.at) == beats[lap].dots.map(\.at))
        #expect(after.dots.allSatisfy { !$0.pressed })
        #expect(beats.last?.dots.isEmpty == true)
    }

    /// Round the resting hand, as a swipe is centred on it, so the circle stays on the glass.
    @Test func aDragCirclesTheRestingHand() {
        let lap = Self.demo(.move(fingers: 3)).performance.first { Self.isTravelling($0) }!

        #expect(lap.dots.map { $0.around! } == Self.stage.fingertips)
    }

    @Test func aRestIsALandingWithNothingAfterIt() {
        let rest = Self.demo(nil)

        #expect(rest.performance.count == 1)
        #expect(rest.performance[0].dots.count == 3)
        #expect(!rest.performance[0].strikes)
        #expect(!rest.loops)
    }

    // MARK: - The first pass

    @Test func fromAnEmptyPadTheHandLandsFirst() {
        let demo = Self.demo(.tap(fingers: 3, count: 2))

        #expect(demo.firstPass(from: []) == demo.performance)
    }

    @Test func aHandUpWhereThePerformanceLandsStaysUp() {
        let demo = Self.demo(.tap(fingers: 3, count: 2))
        let afterATap = Self.taps(in: Self.demo(.tap(fingers: 3, count: 1)).performance).last!

        #expect(demo.firstPass(from: afterATap.dots) == Array(demo.performance.dropFirst()))
    }

    /// Fingers not where the next performance lands would otherwise be dragged there, or jump.
    @Test func aHandUpElsewhereLeavesBeforeThePerformance() {
        let demo = Self.demo(.tap(fingers: 3, count: 1))
        let elsewhere = demo.performance[0].dots.map {
            Pad.Dot(id: $0.id, at: Point(x: $0.at.x + 0.2, y: $0.at.y))
        }

        let pass = demo.firstPass(from: elsewhere)

        #expect(pass[0].dots.isEmpty)
        #expect(pass[0].then == Self.stage.departure)
        #expect(Array(pass.dropFirst()) == demo.performance)
    }

    /// A dot handed over under the name of one still fading out is that dot brought back and moved,
    /// not a landing, so each swipe names its own hand.
    @Test func eachSwipeNamesItsOwnHandAndTheTapsShareOne() {
        let ids = { (gesture: Gesture?) in Set(Self.demo(gesture).performance[0].dots.map(\.id)) }

        #expect(ids(.swipe(fingers: 3, .up)).isDisjoint(with: ids(.swipe(fingers: 3, .down))))
        #expect(ids(.swipe(fingers: 3, .up)).isDisjoint(with: ids(.tap(fingers: 3, count: 1))))
        #expect(ids(.tap(fingers: 3, count: 1)) == ids(.tap(fingers: 3, count: 3)))
        #expect(ids(.tap(fingers: 3, count: 1)) == ids(nil))
        #expect(ids(.click(fingers: 3)) == ids(nil))
    }

    // MARK: - Reading a performance

    private static func leavesFirst(_ pass: [Demo.Beat]) -> Bool {
        guard let leaving = pass.firstIndex(where: { $0.dots.isEmpty }) else { return false }
        return pass[..<leaving].allSatisfy { $0.dots == pass[0].dots }
    }

    private static func taps(in performance: [Demo.Beat]) -> [Demo.Beat] {
        performance.filter(\.strikes)
    }

    private static func isTravelling(_ beat: Demo.Beat) -> Bool {
        !beat.dots.isEmpty && beat.dots.allSatisfy { $0.route != nil }
    }

    /// The page's fingers in a row across a pad, with fades no claim here reads.
    private static func stage(fingers: Int) -> Demo.Stage {
        Demo.Stage(
            fingertips: (0..<fingers).map { Point(x: 0.2 + 0.15 * Double($0), y: 0.5) },
            reach: Demo.Stage.Reach(across: 0.25, up: 0.35),
            arrival: 0.1, departure: 0.3, press: 0.25, travel: 0.8, lap: 1.6)
    }

    private static let stage = stage(fingers: 3)

    private static func demo(
        _ gesture: Gesture?, multiTapInterval: TimeInterval = RecognitionSettings().multiTapInterval
    ) -> Demo {
        Demo(
            performing: gesture, multiTapInterval: multiTapInterval,
            stage: stage(fingers: gesture?.fingers ?? 3))
    }
}

private extension Pad.Dot {
    /// Where a dot travelled in a line from, if it did.
    var from: Point? {
        if case let .line(from)? = route { from } else { nil }
    }

    /// What a dot travelled round, if it did.
    var around: Point? {
        if case let .loop(around)? = route { around } else { nil }
    }
}
