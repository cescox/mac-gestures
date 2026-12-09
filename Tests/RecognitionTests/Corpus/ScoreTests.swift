import Testing

import Recognition

/// The engine against every recording in the corpus, replayed through `read` like the live stream.
/// Every number in the tables is counted from the glass (`Tally`); the rest is the engine's own
/// reading, held by the snapshot.
@Suite struct ScoreTests {
    /// Each run's taps all come out at its finger count, every size the run settles stated. Scored
    /// with the palm guard on: only the palm-brushing runs depend on it.
    @Test(arguments: TapRun.deliberate)
    func aRunsTapsAreTheGestureItsNameSays(_ run: TapRun) throws {
        let concluded = try score(run.recording)
        let sizes = Dictionary(grouping: concluded.tapped.map(\.fingers), by: { $0 }).mapValues(\.count)
        let gestures = Dictionary(grouping: concluded.fired, by: { $0 }).mapValues(\.count)

        let named = gestures[Gesture.tap(fingers: run.fingers, count: run.tapsEach), default: 0]

        #expect(sizes == run.sizes)
        #expect(named > 0)
        #expect(gestures.allSatisfy { $0.key == .tap(fingers: run.fingers, count: run.tapsEach) || $0.value < named })
    }

    /// Each run fires as many swipes as it has bursts, at its finger count and direction, with no
    /// tap and nothing refused. Pins count and direction, not distance.
    @Test(arguments: SwipeRun.deliberate)
    func aRunsSwipesAreTheGestureItsNameSays(_ run: SwipeRun) throws {
        let concluded = try score(run.recording)
        let ways = Dictionary(grouping: concluded.fired.swipes, by: { $0 }).mapValues(\.count)

        #expect(ways == run.ways.reduce(into: [:]) { $0[.swipe(fingers: run.fingers, $1.key)] = $1.value })
        #expect(concluded.tapped.isEmpty)
        #expect(concluded.strayed.isEmpty)
    }

    /// A resting thumb is dropped under the fingers and returns a few millimetres off: its returns
    /// must read as the thumb, or the next swipe's fingers read as hidden and it counts one short.
    /// Scored at the shipped and the widest tap window, with the same result.
    @Test func aRestingThumbNeitherJoinsASwipeNorTakesAFingerFromOne() throws {
        var wide = Thresholds.guarded
        wide.tapWindow = 0.5

        let shipped = try score("3-fingers-swipe-left-with-a-thumb-resting")
        let widest = try score("3-fingers-swipe-left-with-a-thumb-resting", by: wide)

        for concluded in [shipped, widest] {
            let offered = concluded.fired.filter { TapRun.offered.contains($0.fingers) }

            #expect(offered.swipes == Array(repeating: .swipe(fingers: 3, .left), count: 20))
            #expect(offered.taps.isEmpty)
            #expect(concluded.strayed.isEmpty)
        }
        #expect(widest.tapped.map(\.fingers) == shipped.tapped.map(\.fingers))
    }

    /// No tap the app offers may fire. One and two fingers are pointing and scrolling, not false
    /// fires.
    @Test(arguments: OrdinaryRun.all)
    func aRunOfOrdinaryUseFiresNoTapTheAppOffers(_ run: OrdinaryRun) throws {
        let fired = try score(run.recording).fired.filter { TapRun.offered.contains($0.fingers) }

        #expect(fired.taps.isEmpty)
        #expect(fired.swipes == run.swipes)
    }

    /// No tap may come out larger than the fingers, which is what the thumb joining would do.
    @Test(arguments: TappingBesideAThumb.all)
    func noTapBesideARestingThumbIsLargerThanItsFingers(_ stretch: TappingBesideAThumb) throws {
        let sizes = try score(stretch.recording).tapped.map(\.fingers)

        #expect(!sizes.isEmpty)
        #expect(sizes.allSatisfy { $0 <= stretch.fingers })
    }

    /// Read with the guard off, most taps count the brush as a fifth finger; the rest were kept out
    /// by timing alone.
    @Test func withTheGuardOffMostBrushesAreAFifthFinger() throws {
        let run = TapRun.deliberate.first { $0.recording == "4-fingers-1-tap-with-a-palm-brushing" }!
        var off = Thresholds()
        off.palmGuard = nil
        let taps = try score(run.recording, by: off).tapped.map(\.fingers)
        let sizes = Dictionary(grouping: taps, by: { $0 }).mapValues(\.count)

        #expect(taps.count == run.sizes.values.reduce(0, +))
        #expect(Set(sizes.keys).isSubset(of: [4, 5]))
        #expect(sizes[5, default: 0] > sizes[4, default: 0])
    }

    /// Counted from the glass as each press arrived, never from the engine: the resting thumb and a
    /// palm at the edge are no finger of it.
    @Test(arguments: ClickRun.deliberate)
    func aPressIsMadeWithTheFingersAndNotTheThumbOrPalm(_ run: ClickRun) throws {
        var recogniser = Recogniser(thresholds: .guarded)
        var pressedWith: [Int] = []

        _ = recogniser.replay(try Replay.of(run.recording)) { event, recogniser in
            if case .pressed = event { pressedWith.append(recogniser.fingersDown) }
        }

        #expect(Dictionary(grouping: pressedWith, by: { $0 }).mapValues(\.count) == run.heard)
    }

    /// The run of two is the right button, whose dropped finger returns around the release: those
    /// pieces are still the press's. A press heard short still clicks with every finger of its
    /// frame.
    @Test(arguments: ClickRun.deliberate)
    func aRunsClicksAreClicksOfItsFingersAndNothingElse(_ run: ClickRun) throws {
        let concluded = try score(run.recording)
        let clicks = Dictionary(grouping: concluded.fired, by: { $0 }).mapValues(\.count)

        #expect(clicks == [.click(fingers: run.fingers): run.clicks])
        #expect(concluded.tapped.isEmpty)
        #expect(concluded.strayed.isEmpty)
    }

    /// Each moving stroke is one move, begun and ended once, and a press never changes whether a
    /// hand swipes. In the pressed run one hand moves as two: the stream went silent on a finger
    /// without a lift, so the next hand's third finger moves the old contact.
    @Test(arguments: MoveRun.deliberate)
    func aRunsMovesEachBeginOnceAndEndOnce(_ run: MoveRun) throws {
        let concluded = try score(run.recording)
        let order = concluded.compactMap { event -> String? in
            switch event {
            case .began: "began"
            case .ended: "ended"
            default: nil
            }
        }

        #expect(concluded.begun.count == run.moves)
        #expect(concluded.begun.allSatisfy { $0.fingers <= run.fingers })
        #expect(concluded.ended.map(\.id) == concluded.begun.map(\.id))
        #expect(order == Array(repeating: ["began", "ended"], count: concluded.begun.count).flatMap { $0 })
        #expect(concluded.fired.swipes.count == run.moves)
        #expect(concluded.tapped.isEmpty)
        #expect(concluded.strayed.isEmpty)
    }

    /// Two fingers pressed and slid with the button held: no finger of a press is ever a tap or
    /// refusal, and no press is a click. The one tap is a finger of the moving hand lifting and
    /// landing again seconds after the button came up.
    @Test(arguments: zip(
        ["2-fingers-move-pressed", "2-fingers-move-pressed-released-while-moving"], [0, 1]
    ))
    func aPressedTwoFingerDragIsNeitherATapNorAClick(_ recording: String, taps: Int) throws {
        let concluded = try score(recording)

        #expect(concluded.tapped.map(\.fingers) == Array(repeating: 1, count: taps))
        #expect(concluded.strayed.isEmpty)
        #expect(!concluded.fired.contains { if case .click = $0.kind { true } else { false } })
    }

    /// Only the wobble that went past the drift together and settled back is a swipe and a move.
    @Test func onlyTheWobbleThatCrossedTheDriftBeginsAMove() throws {
        let concluded = try score("3-fingers-1-tap-wobbling")

        #expect(concluded.begun.map(\.fingers) == [3])
        #expect(concluded.ended.map(\.fingers) == [3])
        #expect(concluded.fired.swipes == [Gesture.swipe(fingers: 3, .up)])
    }

    /// A thumb lands well inside the width and nothing else of a tap nears an edge. Swipes of one
    /// finger are left out: a lone contact sliding along the edge is what the guard can silence.
    @Test(arguments: try Replay.corpus().filter { !Self.madeForTheGuard.contains($0) })
    func theGuardChangesNothingOnARunMadeWithoutIt(_ recording: String) throws {
        let guarded = try score(recording).withoutLoneSwipes
        let unguarded = try score(recording, by: Thresholds()).withoutLoneSwipes

        #expect(guarded.tapped.map(\.fingers) == unguarded.tapped.map(\.fingers))
        #expect(guarded.fired == unguarded.fired)
        #expect(guarded.strayed.map(\.travel) == unguarded.strayed.map(\.travel))
        #expect(guarded.instants == unguarded.instants)
    }

    @Test(arguments: try Replay.corpus())
    func withMultipleTapsOffEveryTapIsItsOwnSingleTapGesture(_ recording: String) throws {
        let counted = try score(recording)
        let atOnce = try score(recording, by: Thresholds.guarded.singles)

        #expect(atOnce.tapped.map(\.fingers) == counted.tapped.map(\.fingers))
        #expect(atOnce.strayed.map(\.travel) == counted.strayed.map(\.travel))
        #expect(atOnce.fired.swipes == counted.fired.swipes)
        #expect(atOnce.fired.taps == atOnce.tapped.map { Gesture.tap(fingers: $0.fingers, count: 1) })

        let lifts = atOnce.compactMap { if case let .tapped(_, at) = $0 { at } else { nil } }
        #expect(lifts == counted.compactMap { if case let .tapped(_, at) = $0 { at } else { nil } })
        #expect(tapsFired(in: atOnce) == lifts)
        #expect(swipesFired(in: atOnce) == swipesFired(in: counted))

        func tapsFired(in events: [GestureEvent]) -> [Instant] {
            events.compactMap {
                if case let .fired(gesture, at) = $0, case .tap = gesture.kind { at } else { nil }
            }
        }
        func swipesFired(in events: [GestureEvent]) -> [Instant] {
            events.compactMap {
                if case let .fired(gesture, at) = $0, case .swipe = gesture.kind { at } else { nil }
            }
        }
    }

    /// One finger's lift is stated by omission: a reader of the phase alone would leave the stroke
    /// open, and a dot on the glass, for the life of the process.
    @Test func aSwipeWhoseFingerLeavesByOmissionStillSettles() throws {
        var recogniser = Recogniser(thresholds: .guarded)
        let concluded = try recogniser.replay("2-fingers-swiping-with-a-lift-left-out")

        // The lone fingers it also swipes with are the engine's reading, held by the snapshot.
        #expect(concluded.fired.swipes.filter { $0.fingers == 2 } == [
            .swipe(fingers: 2, .up), .swipe(fingers: 2, .up),
        ])
        #expect(concluded.strayed.isEmpty)
        #expect(concluded.tapped.isEmpty)
        #expect(recogniser.strokes.isEmpty)
    }

    /// Another finger must always be farther away than a hidden contact's return, which the guard
    /// relies on to tell them apart. The return's own distance is pinned by the resting-thumb run.
    @Test func noTwoTouchesAreEverAsCloseAsTheFingerSpacing() throws {
        var apart = Millimetres(.infinity)

        for recording in try Replay.corpus() {
            for (event, _) in try Replay.of(recording) {
                guard case let .touches(touches) = event else { continue }
                let down = touches.filter { !$0.phase.isDisjoint(with: .touching) }
                for (index, one) in down.enumerated() {
                    for other in down[(index + 1)...] where one.trackpad == other.trackpad {
                        let distance = one.size.position(of: one.point)
                            .distance(to: other.size.position(of: other.point))
                        apart = min(apart, distance)
                    }
                }
            }
        }

        #expect(apart > Recogniser.fingerSpacing, "two touches were \(apart.value) mm apart")
        // A rule that brings two fingers nearer shows up here, not as the guard accepting another
        // finger.
        #expect(apart > 14, "the closest two touches got was \(apart.value) mm")
    }

    /// A press never released would pin how the engine ends a press it never heard end, not a
    /// click.
    @Test(arguments: try Replay.corpus())
    func everyPressIsReleasedBeforeTheNext(_ recording: String) throws {
        var down = false

        for (event, at) in try Replay.of(recording) {
            switch event {
            case .pressed:
                #expect(!down, "pressed again at \(at.value) s with the button still down")
                down = true
            case .released:
                #expect(down, "released at \(at.value) s with the button up")
                down = false
            default:
                break
            }
        }
        #expect(!down, "the last press is never released")
    }

    /// A table left out fails `everyRecordingIsHeldByAClaimOrSaysWhyNot`.
    private static let runs: [any Run] = ([
        TapRun.deliberate, SwipeRun.deliberate, ClickRun.deliberate, MoveRun.deliberate,
        OrdinaryRun.all, TappingBesideAThumb.all,
    ] as [[any Run]]).flatMap { $0 }

    @Test func everyNumberInTheTablesIsWhatTheGlassCounts() throws {
        for run in Self.runs {
            let disagreement = try run.whereTheGlassDisagrees()
            #expect(disagreement == nil, "\(run.recording): the glass counts \(disagreement ?? "")")
        }
    }

    @Test func aRunsNameStatesItsFingers() {
        for run in Self.runs {
            guard let fingers = run.namedFingers else { continue }
            #expect(run.recording.hasPrefix(fingers == 1 ? "1-finger-" : "\(fingers)-fingers-"), "\(run.recording)")
        }
        for run in TapRun.deliberate {
            let taps = run.tapsEach == 1 ? "-1-tap" : "-\(run.tapsEach)-taps"
            #expect(run.recording.contains(taps), "\(run.recording)")
        }
    }

    /// A file dropped in the folder fails until someone says what it is for.
    @Test func everyRecordingIsHeldByAClaimOrSaysWhyNot() throws {
        let held = Self.runs.map(\.recording)
            + Self.heldByTestsOfTheirOwn + Self.heldByTheSnapshotAlone.keys

        #expect(Set(held) == Set(try Replay.corpus()))
    }

    /// The first twenty clean ones, so every run weighs the same; an exception that no longer is
    /// one fails.
    @Test func aDeliberateRunHoldsTwentyGesturesOrSaysWhyNot() throws {
        for run in Self.runs {
            guard let gestures = run.deliberateGestures else { continue }
            if Self.notTwenty[run.recording] == nil {
                #expect(gestures == 20, "\(run.recording) holds \(gestures)")
            } else {
                #expect(gestures != 20, "\(run.recording) holds twenty, and is listed as not")
            }
        }
        #expect(Set(Self.notTwenty.keys).isSubset(of: try Replay.corpus()))
    }

    private static let notTwenty = [
        "3-fingers-click-with-a-thumb-resting":
            "the thumb lifts and lands again on its own only after the twentieth press, and the presses heard around it are what the run is for",
        "5-fingers-click-with-a-palm-resting": "the session holds seventeen clean presses",
        "3-fingers-click-with-a-palm-brushing": "the session holds five presses whose palm lands inside the shipped border",
    ]

    /// Each has a contact at the edge beside the fingers, kept out by the guard, so they read
    /// differently with it off.
    private static let madeForTheGuard: Set = [
        "4-fingers-1-tap-with-a-palm-brushing", "3-fingers-click-with-a-palm-brushing",
        "5-fingers-click-with-a-palm-resting",
    ]

    private static let heldByTestsOfTheirOwn = [
        "3-fingers-swipe-left-with-a-thumb-resting", "3-fingers-1-tap-wobbling", "2-fingers-move-pressed",
        "2-fingers-move-pressed-released-while-moving", "2-fingers-swiping-with-a-lift-left-out",
    ]

    private static let heldByTheSnapshotAlone = [
        "4-fingers-double-tapping-with-tap-to-click":
            "macOS presses as the second tap's first finger lands, and that press swallows the tap: nothing at the button-down tells Tap to Click's press from a real one, so no count of taps can be held to it",
        "drumming-with-a-thumb-resting":
            "free drumming, which nobody counted: no size or number of taps can be stated from the glass",
    ]

    private func score(_ recording: String, by thresholds: Thresholds = .guarded) throws -> [GestureEvent] {
        var recogniser = Recogniser(thresholds: thresholds)
        return try recogniser.replay(recording)
    }
}

/// One recording a table holds, and what every check on the tables asks of it.
protocol Run: Sendable {
    var recording: String { get }
    var namedFingers: Int? { get }
    var deliberateGestures: Int? { get }
    func whereTheGlassDisagrees() throws -> String?
}

/// One recording of deliberate swipes; `ways` is counted by `Tally` from the reports.
struct SwipeRun: Sendable {
    let recording: String
    let fingers: Int
    let ways: [Direction: Int]

    static let deliberate = [
        SwipeRun(recording: "3-fingers-swipe-left", fingers: 3, ways: [.left: 20]),
        SwipeRun(recording: "3-fingers-swipe-right", fingers: 3, ways: [.right: 20]),
        SwipeRun(recording: "3-fingers-swipe-up", fingers: 3, ways: [.up: 20]),
        SwipeRun(recording: "3-fingers-swipe-down", fingers: 3, ways: [.down: 20]),
        SwipeRun(recording: "4-fingers-swipe-left", fingers: 4, ways: [.left: 20]),
        SwipeRun(recording: "3-fingers-swipe-left-diagonally", fingers: 3, ways: [.left: 20]),
        // The window must not decide where a swipe may start.
        SwipeRun(recording: "3-fingers-swipe-left-after-a-pause", fingers: 3, ways: [.left: 20]),
        SwipeRun(recording: "3-fingers-swipe-left-fast", fingers: 3, ways: [.left: 20]),
    ]
}

/// One recording of a hand moving: its finger count, and how many times it crossed the drift.
struct MoveRun: Sendable {
    let recording: String
    let fingers: Int
    let moves: Int

    static let deliberate = [
        MoveRun(recording: "3-fingers-move", fingers: 3, moves: 20),
        MoveRun(recording: "3-fingers-move-pressed", fingers: 3, moves: 20),
        MoveRun(recording: "3-fingers-move-with-a-thumb-resting", fingers: 3, moves: 20),
        MoveRun(recording: "3-fingers-move-on-a-smaller-trackpad", fingers: 3, moves: 20),
        MoveRun(recording: "3-fingers-short-move-pressed", fingers: 3, moves: 20),
    ]
}

struct OrdinaryRun: Sendable {
    let recording: String
    let swipes: [Gesture]

    static let all = [
        OrdinaryRun(recording: "a-hand-placed-and-lifted", swipes: []),
        OrdinaryRun(recording: "scrolling-and-pointing", swipes: [.swipe(fingers: 3, .right), .swipe(fingers: 3, .left)]),
        OrdinaryRun(recording: "typing", swipes: []),
    ]
}

/// One recording of deliberate clicks, all counted from the glass.
struct ClickRun: Sendable {
    let recording: String
    let fingers: Int
    /// As the event filter judges a press: a resting thumb or an edge palm is no finger, but a
    /// thumb alone on the glass counts. A press heard ahead of a landing finger's report counts
    /// short.
    let heard: [Int: Int]
    /// Presses with a finger down; one heard with none, or only a resting thumb, is macOS's.
    let clicks: Int
    var resting: Position? = nil

    static let deliberate = [
        ClickRun(recording: "1-finger-click", fingers: 1, heard: [1: 20], clicks: 20),
        ClickRun(recording: "2-fingers-click", fingers: 2, heard: [2: 19, 1: 1], clicks: 20),
        ClickRun(recording: "3-fingers-click", fingers: 3, heard: [3: 20], clicks: 20),
        ClickRun(
            recording: "3-fingers-click-with-a-thumb-resting", fingers: 3, heard: [3: 34, 2: 1, 1: 2], clicks: 36,
            resting: Position(x: 36, y: 17)
        ),
        ClickRun(recording: "3-fingers-click-with-a-palm-brushing", fingers: 3, heard: [3: 5], clicks: 5),
        ClickRun(recording: "4-fingers-click", fingers: 4, heard: [4: 14, 3: 3, 0: 3], clicks: 17),
        ClickRun(recording: "4-fingers-click-in-quick-succession", fingers: 4, heard: [4: 14, 3: 1, 2: 1, 0: 4], clicks: 16),
        ClickRun(recording: "5-fingers-click", fingers: 5, heard: [5: 20], clicks: 20),
        ClickRun(recording: "5-fingers-click-with-a-palm-resting", fingers: 5, heard: [5: 17], clicks: 17),
    ]
}

/// One stretch of live use with a thumb resting through it, and the fingers that tapped beside it.
struct TappingBesideAThumb: Sendable {
    let recording: String
    let fingers: Int

    static let all = [
        TappingBesideAThumb(recording: "2-fingers-tapping-with-a-thumb-resting", fingers: 2),
        TappingBesideAThumb(recording: "3-fingers-tapping-with-a-thumb-resting", fingers: 3),
    ]
}

/// One recording of deliberate taps. `sizes` is of this corpus: it stops a change that keeps the
/// modal size but loses half the taps from passing.
struct TapRun: Sendable {
    let recording: String
    let fingers: Int
    let tapsEach: Int
    let sizes: [Int: Int]
    var resting: Position? = nil

    /// Stated again from the app's `OfferedGestures.fingerCounts`, which this package cannot
    /// import.
    static let offered = 3 ... 5

    static let deliberate = [
        TapRun(recording: "3-fingers-1-tap", fingers: 3, tapsEach: 1, sizes: [3: 20]),
        TapRun(
            recording: "3-fingers-1-tap-with-a-finger-resting", fingers: 3, tapsEach: 1, sizes: [3: 20],
            resting: Position(x: 20.3, y: 22)
        ),
        TapRun(
            recording: "3-fingers-3-taps-with-a-finger-resting", fingers: 3, tapsEach: 3, sizes: [3: 60],
            resting: Position(x: 14, y: 19.8)
        ),
        TapRun(recording: "4-fingers-1-tap", fingers: 4, tapsEach: 1, sizes: [4: 20]),
        TapRun(recording: "5-fingers-1-tap", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        TapRun(recording: "5-fingers-1-tap-with-a-palm-resting", fingers: 5, tapsEach: 1, sizes: [5: 20]),
        TapRun(recording: "5-fingers-2-taps", fingers: 5, tapsEach: 2, sizes: [5: 40]),
        TapRun(recording: "4-fingers-1-tap-with-a-palm-brushing", fingers: 4, tapsEach: 1, sizes: [4: 20]),
        TapRun(recording: "1-finger-1-tap-with-tap-to-click", fingers: 1, tapsEach: 1, sizes: [1: 20]),
        TapRun(recording: "2-fingers-1-tap-with-tap-to-click", fingers: 2, tapsEach: 1, sizes: [2: 20]),
    ]
}

extension TapRun: Run {
    var namedFingers: Int? { fingers }
    var deliberateGestures: Int? { sizes.values.reduce(0, +) / tapsEach }

    func whereTheGlassDisagrees() throws -> String? {
        let glass = try Tally(recording, resting: resting)
        return sizes == glass.taps ? nil : "\(glass.taps)"
    }
}

extension SwipeRun: Run {
    var namedFingers: Int? { fingers }
    var deliberateGestures: Int? { ways.values.reduce(0, +) }

    func whereTheGlassDisagrees() throws -> String? {
        let glass = try Tally(recording).swipes(fingers: fingers)
        return ways == glass ? nil : "\(glass)"
    }
}

extension ClickRun: Run {
    var namedFingers: Int? { fingers }
    var deliberateGestures: Int? { heard.values.reduce(0, +) }

    func whereTheGlassDisagrees() throws -> String? {
        let glass = try Tally(recording, resting: resting)
        return heard == glass.heard && clicks == glass.clicks
            ? nil : "\(glass.heard), \(glass.clicks) clicks"
    }
}

extension MoveRun: Run {
    var namedFingers: Int? { fingers }
    var deliberateGestures: Int? { moves }

    func whereTheGlassDisagrees() throws -> String? {
        let crossed = try Tally(recording).swipes(fingers: fingers).values.reduce(0, +)
        return moves == crossed ? nil : "\(crossed)"
    }
}

extension OrdinaryRun: Run {
    var namedFingers: Int? { nil }
    var deliberateGestures: Int? { nil }

    func whereTheGlassDisagrees() throws -> String? {
        let tally = try Tally(recording)
        let glass = TapRun.offered.flatMap { fingers in
            tally.swipes(fingers: fingers).flatMap { way, count in
                Array(repeating: Gesture.swipe(fingers: fingers, way), count: count)
            }
        }
        let counted = { (gestures: [Gesture]) in Dictionary(grouping: gestures, by: { $0 }).mapValues(\.count) }
        return counted(swipes) == counted(glass) ? nil : "\(glass)"
    }
}

/// Live use, so nobody counted its taps.
extension TappingBesideAThumb: Run {
    var namedFingers: Int? { fingers }
    var deliberateGestures: Int? { nil }
    func whereTheGlassDisagrees() -> String? { nil }
}
