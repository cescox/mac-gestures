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

    /// Nothing the app offers may fire in runs of ordinary use. One and two fingers are pointing
    /// and scrolling, so a gesture of one or two is not a false fire.
    @Test(arguments: ["hand-planted", "scrolling-and-pointing", "typing"])
    func aRunOfOrdinaryUseFiresNothingTheAppOffers(_ recording: String) throws {
        let fired = try score(recording).fired.filter { Run.offered.contains($0.fingers) }

        #expect(fired.isEmpty)
    }

    /// A thumb rests bottom-left throughout: it neither taps on its own nor joins the fingers'
    /// taps, so a run settles exactly the sizes its fingers made. The tallies are of this corpus.
    @Test(arguments: [
        Stretch(recording: "resting-thumb-2f-tapping", sizes: [2: 63]),
        Stretch(recording: "resting-thumb-3f-tapping", sizes: [1: 1, 3: 52]),
        Stretch(recording: "resting-thumb-drumming", sizes: [1: 14, 2: 10, 3: 11]),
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
        let taps = try score("4f-1t-palm-brushing", by: off).taps.map(\.fingers)

        #expect(Dictionary(grouping: taps, by: { $0 }).mapValues(\.count) == [4: 12, 5: 41])
    }

    /// The guard loses no real finger: recordings made before it existed settle the same outcomes
    /// at the same instants with it on and off.
    @Test(arguments: corpus.filter { $0 != "4f-1t-palm-brushing" })
    func theGuardChangesNothingOnARunMadeWithoutIt(_ recording: String) throws {
        var off = Thresholds()
        off.isPalmGuardOn = false
        let guarded = try score(recording)
        let unguarded = try score(recording, by: off)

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
        #expect(atOnce.fired == atOnce.taps.map { Gesture.taps(fingers: $0.fingers, count: 1) })

        let lifts = atOnce.compactMap { if case let .tap(_, at) = $0 { at } else { nil } }
        let fired = atOnce.compactMap { if case let .fired(_, at) = $0 { at } else { nil } }
        #expect(lifts == counted.compactMap { if case let .tap(_, at) = $0 { at } else { nil } })
        #expect(fired == lifts)
    }

    /// One finger's lift is stated by omission: a reader of the phase alone would leave the stroke
    /// open, and a dot on the glass, for the life of the process.
    @Test func aSwipeWhoseFingerLeavesByOmissionIsStillRefused() throws {
        let outcomes = try score("swiping-with-a-lift-left-out")

        // Three refusals: one per swipe, and the leftover contact, judged on its own and refused
        // like them.
        #expect(outcomes.refused.map(\.travel).count == 3)
        // Nothing here is a tap: both swipes and what they leave behind are refused.
        #expect(outcomes.taps.isEmpty)
    }

    /// No two touches are ever as close as the finger spacing. The guard lets a held contact go
    /// when its touch returns farther than that, assuming another finger is always farther away
    /// than a return; this is that half. The other half, that returns stay within it, is not
    /// defended by this corpus.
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

        #expect(apart > Glass.fingerSpacing, "two touches were \(apart.value) mm apart")
        // A rule that brings two fingers nearer shows up here, not as the guard accepting another
        // finger.
        #expect(apart > 15, "the closest two touches got was \(apart.value) mm")
    }

    /// Every recording the suite carries, so an edge cannot be measured against a subset.
    private static let corpus =
        deliberateRecordings + ["hand-planted", "scrolling-and-pointing", "typing",
                                "swiping-with-a-lift-left-out", "resting-thumb-2f-tapping",
                                "resting-thumb-3f-tapping", "resting-thumb-drumming"]

    private static let deliberateRecordings = Run.deliberate.map(\.recording)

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
        Run(recording: "3f-1t", fingers: 3, tapsEach: 1, sizes: [3: 20]),
        Run(recording: "3f-1t-finger-resting", fingers: 3, tapsEach: 1, sizes: [3: 20]),
        Run(recording: "3f-3t-finger-resting", fingers: 3, tapsEach: 3, sizes: [3: 60]),
        Run(recording: "4f-1t", fingers: 4, tapsEach: 1, sizes: [4: 20]),
        Run(recording: "5f-1t", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        Run(recording: "5f-1t-palm-parked", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        Run(recording: "5f-2t", fingers: 5, tapsEach: 2, sizes: [5: 40]),
        Run(recording: "4f-1t-palm-brushing", fingers: 4, tapsEach: 1, sizes: [4: 53]),
    ]
}
