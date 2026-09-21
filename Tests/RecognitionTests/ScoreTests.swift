import Testing

import Recognition

/// The engine against every recording, replayed through `read` event by event, the door the live
/// stream uses. Scored against the stream, never against a claim about what was performed.
@Suite struct ScoreTests {
    /// Each run's taps all come out at its finger count, every size the run settles stated. Scored
    /// with the palm guard on, though it ships off: only the palm-brushing run depends on it.
    @Test(arguments: Run.deliberate)
    func aRunsTapsAreTheGestureItsNameSays(_ run: Run) throws {
        let outcomes = try score(run.recording)
        let sizes = Dictionary(grouping: outcomes.taps.map(\.fingers), by: { $0 }).mapValues(\.count)
        let gestures = Dictionary(grouping: outcomes.fired, by: { $0 }).mapValues(\.count)

        #expect(sizes == run.sizes)
        #expect(gestures.values.max() == gestures[Gesture.taps(fingers: run.fingers, count: run.tapsEach)])
    }

    /// Each run fires as many swipes as it has bursts, at its finger count and direction, with no
    /// tap and nothing refused. Pins count and direction, not distance.
    @Test(arguments: SwipeRun.deliberate)
    func aRunsSwipesAreTheGestureItsNameSays(_ run: SwipeRun) throws {
        let outcomes = try score(run.recording)
        let ways = Dictionary(grouping: outcomes.fired.swipes, by: { $0 }).mapValues(\.count)

        #expect(ways == run.ways.reduce(into: [:]) { $0[.swipe(fingers: run.fingers, $1.key)] = $1.value })
        #expect(outcomes.taps.isEmpty)
        #expect(outcomes.refused.isEmpty)
    }

    /// A resting thumb is dropped under the fingers and returns a few millimetres off: its returns
    /// must read as the thumb, or the next swipe's fingers read as hidden and it counts one short.
    /// Scored at the shipped and the widest tap window, with the same result.
    @Test func aRestingThumbNeitherJoinsASwipeNorTakesAFingerFromOne() throws {
        var wide = Self.guarded
        wide.tapWindow = 0.5

        for thresholds in [Self.guarded, wide] {
            let outcomes = try score("swipe-3f-left-thumb-resting", by: thresholds)
            let swipes = Dictionary(grouping: outcomes.fired.swipes, by: { $0 }).mapValues(\.count)

            #expect(swipes == [.swipe(fingers: 3, .left): 20, .swipe(fingers: 1, .up): 1])
            #expect(outcomes.refused.isEmpty)
            #expect(outcomes.taps.map(\.fingers) == [1])
        }
    }

    /// No tap the app offers may fire. One and two fingers are pointing and scrolling, not false
    /// fires.
    @Test(arguments: [
        OrdinaryRun(recording: "use-hand-planted", swipes: []),
        OrdinaryRun(recording: "use-scrolling-and-pointing", swipes: [.swipe(fingers: 3, .right), .swipe(fingers: 3, .left)]),
        OrdinaryRun(recording: "use-typing", swipes: []),
    ])
    func aRunOfOrdinaryUseFiresNoTapTheAppOffers(_ run: OrdinaryRun) throws {
        let fired = try score(run.recording).fired.filter { Run.offered.contains($0.fingers) }

        #expect(fired.taps.isEmpty)
        #expect(fired.swipes == run.swipes)
    }

    /// A thumb rests bottom-left throughout: it neither taps on its own nor joins the fingers'
    /// taps, so a run settles exactly the sizes its fingers made. The tallies are of this corpus.
    @Test(arguments: [
        Stretch(recording: "use-2f-tapping-thumb-resting", sizes: [2: 63]),
        Stretch(recording: "use-3f-tapping-thumb-resting", sizes: [1: 1, 3: 52]),
        Stretch(recording: "use-drumming-thumb-resting", sizes: [1: 14, 2: 10, 3: 11]),
    ])
    func aRestingThumbNeitherTapsNorJoinsATap(_ stretch: Stretch) throws {
        let sizes = Dictionary(grouping: try score(stretch.recording).taps.map(\.fingers), by: { $0 })
            .mapValues(\.count)

        #expect(sizes == stretch.sizes)
    }

    /// Read with the guard off, most taps count the brush as a fifth finger; the rest were kept out
    /// by timing alone.
    @Test func withTheGuardOffMostBrushesAreAFifthFinger() throws {
        var off = Thresholds()
        off.isPalmGuardOn = false
        let taps = try score("tap-4f-x1-palm-brushing", by: off).taps.map(\.fingers)

        #expect(Dictionary(grouping: taps, by: { $0 }).mapValues(\.count) == [4: 12, 5: 41])
    }

    /// A thumb lands well inside the width and nothing else of a tap nears an edge. Swipes of one
    /// finger are left out: a lone contact sliding along the edge is what the guard can silence.
    @Test(arguments: corpus.filter { $0 != "tap-4f-x1-palm-brushing" })
    func theGuardChangesNothingOnARunMadeWithoutIt(_ recording: String) throws {
        var off = Thresholds()
        off.isPalmGuardOn = false
        let guarded = try score(recording).withoutLoneSwipes
        let unguarded = try score(recording, by: off).withoutLoneSwipes

        #expect(guarded.taps.map(\.fingers) == unguarded.taps.map(\.fingers))
        #expect(guarded.fired == unguarded.fired)
        #expect(guarded.refused.map(\.travel) == unguarded.refused.map(\.travel))
        #expect(guarded.instants == unguarded.instants)
    }

    @Test(arguments: corpus)
    func withMultipleTapsOffEveryTapIsItsOwnSingleTapGesture(_ recording: String) throws {
        let counted = try score(recording)
        let atOnce = try score(recording, by: Self.singles)

        #expect(atOnce.taps.map(\.fingers) == counted.taps.map(\.fingers))
        #expect(atOnce.refused.map(\.travel) == counted.refused.map(\.travel))
        #expect(atOnce.fired.swipes == counted.fired.swipes)
        #expect(atOnce.fired.taps == atOnce.taps.map { Gesture.taps(fingers: $0.fingers, count: 1) })

        let lifts = atOnce.compactMap { if case let .accepted(_, at) = $0 { at } else { nil } }
        let fired = atOnce.compactMap { if case let .fired(.taps, at) = $0 { at } else { nil } }
        let swiped = atOnce.compactMap { if case let .fired(.swipe, at) = $0 { at } else { nil } }
        #expect(lifts == counted.compactMap { if case let .accepted(_, at) = $0 { at } else { nil } })
        #expect(swiped == counted.compactMap { if case let .fired(.swipe, at) = $0 { at } else { nil } })
        #expect(fired == lifts)
    }

    /// One finger's lift is stated by omission: a reader of the phase alone would leave the stroke
    /// open, and a dot on the glass, for the life of the process.
    @Test func aSwipeWhoseFingerLeavesByOmissionStillSettles() throws {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var outcomes: [Outcome] = []
        for event in try Replay.of("use-swiping-with-a-lift-left-out") {
            outcomes += recogniser.read(event.samples, at: event.at)
        }
        outcomes += recogniser.everythingStillOwed()

        // Both swipes fire, and so do two lone fingers: enough for the engine, not for the product.
        #expect(outcomes.fired.swipes == [
            .swipe(fingers: 2, .up), .swipe(fingers: 2, .up), .swipe(fingers: 1, .up), .swipe(fingers: 1, .down),
        ])
        #expect(outcomes.refused.isEmpty)
        #expect(outcomes.taps.isEmpty)
        #expect(recogniser.glass.isEmpty)
    }

    /// Another finger must always be farther away than a hidden contact's return, which the guard
    /// relies on to tell them apart. The return's own distance is pinned by the resting-thumb run.
    @Test func noTwoTouchesAreEverAsCloseAsTheFingerSpacing() throws {
        var apart = Millimetres(.infinity)

        for recording in Self.corpus {
            for event in try Replay.of(recording) {
                let down = event.samples.filter { $0.phase == .down }
                for (index, one) in down.enumerated() {
                    for other in down[(index + 1)...] where one.trackpad == other.trackpad {
                        apart = min(apart, one.position.distance(to: other.position))
                    }
                }
            }
        }

        #expect(apart > Recogniser.fingerSpacing, "two touches were \(apart.value) mm apart")
        // A rule that brings two fingers nearer shows up here, not as the guard accepting another
        // finger.
        #expect(apart > 15, "the closest two touches got was \(apart.value) mm")
    }

    /// Every recording the suite carries, so an edge cannot be measured against a subset.
    private static let corpus =
        deliberateRecordings + ["use-hand-planted", "use-scrolling-and-pointing", "use-typing",
                                "use-swiping-with-a-lift-left-out", "use-2f-tapping-thumb-resting",
                                "use-3f-tapping-thumb-resting", "use-drumming-thumb-resting",
                                "swipe-3f-left-thumb-resting"]

    private static let deliberateRecordings =
        Run.deliberate.map(\.recording) + SwipeRun.deliberate.map(\.recording)

    /// What the app ships with plus the palm guard on, the setting the corpus is judged at.
    private static var guarded: Thresholds {
        var thresholds = Thresholds()
        thresholds.isPalmGuardOn = true
        return thresholds
    }

    /// `guarded` with multiple taps off; they ship on, so every test of the switch says so.
    private static var singles: Thresholds {
        var thresholds = guarded
        thresholds.isMultiTapOn = false
        return thresholds
    }

    private func score(_ recording: String, by thresholds: Thresholds = guarded) throws -> [Outcome] {
        var recogniser = Recogniser(thresholds: thresholds)
        var outcomes: [Outcome] = []

        for event in try Replay.of(recording) {
            outcomes += recogniser.read(event.samples, at: event.at)
        }
        return outcomes + recogniser.everythingStillOwed()
    }
}

/// One recording of deliberate swipes; `ways` is counted from the frames, never from the engine.
struct SwipeRun: Sendable {
    let recording: String
    let fingers: Int
    let ways: [Direction: Int]

    static let deliberate = [
        SwipeRun(recording: "swipe-3f-left", fingers: 3, ways: [.left: 20]),
        SwipeRun(recording: "swipe-3f-right", fingers: 3, ways: [.right: 20]),
        SwipeRun(recording: "swipe-3f-up", fingers: 3, ways: [.up: 20]),
        SwipeRun(recording: "swipe-3f-down", fingers: 3, ways: [.down: 20]),
        SwipeRun(recording: "swipe-4f-left", fingers: 4, ways: [.left: 20]),
        SwipeRun(recording: "swipe-3f-left-diagonal", fingers: 3, ways: [.left: 20]),
        // The window must not decide where a swipe may start.
        SwipeRun(recording: "swipe-3f-left-hesitating", fingers: 3, ways: [.left: 20]),
        SwipeRun(recording: "swipe-3f-left-fast", fingers: 3, ways: [.left: 20]),
    ]
}

struct OrdinaryRun: Sendable {
    let recording: String
    let swipes: [Gesture]
}

/// One stretch of ordinary use with a finger resting through it, and how many taps of each size it
/// settles: all the fingers', none the resting finger's.
struct Stretch: Sendable {
    let recording: String
    let sizes: [Int: Int]
}

/// One recording of deliberate taps. `sizes` is of this corpus: it stops a change that keeps the
/// modal size but loses half the taps from passing.
struct Run: Sendable {
    let recording: String
    let fingers: Int
    let tapsEach: Int
    let sizes: [Int: Int]

    /// The finger counts the app binds an action to; one and two are pointing and scrolling.
    static let offered = 3 ... 5

    static let deliberate = [
        Run(recording: "tap-3f-x1", fingers: 3, tapsEach: 1, sizes: [3: 20]),
        Run(recording: "tap-3f-x1-finger-resting", fingers: 3, tapsEach: 1, sizes: [3: 20]),
        Run(recording: "tap-3f-x3-finger-resting", fingers: 3, tapsEach: 3, sizes: [3: 60]),
        Run(recording: "tap-4f-x1", fingers: 4, tapsEach: 1, sizes: [4: 20]),
        Run(recording: "tap-5f-x1", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        Run(recording: "tap-5f-x1-palm-parked", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        Run(recording: "tap-5f-x2", fingers: 5, tapsEach: 2, sizes: [5: 40]),
        Run(recording: "tap-4f-x1-palm-brushing", fingers: 4, tapsEach: 1, sizes: [4: 53]),
    ]
}
