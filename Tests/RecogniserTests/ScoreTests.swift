import Foundation
import Frames
import Mappings
import Recogniser
import Recordings
import Scoring
import Testing

/// What the recogniser makes of each recording, one at a time.
///
/// `RecogniserTests` pins what each rule means; these pin that the rules together recognise what a
/// person actually did.
@Suite struct ScoreTests {
    /// Offering a gesture the recordings cannot speak for fails the build.
    @Test func everyOfferedGestureHasACountedRunBehindIt() throws {
        let offered = Set(Offered.fingers.flatMap { fingers in
            (1...Offered.tapCeiling).map { Gesture(fingers: fingers, taps: $0) }
        })
        let scored = try countedRuns.map { run in
            let claim = try countedClaim(of: run.name).claim
            return Gesture(fingers: claim.fingers, taps: claim.taps)
        }

        #expect(offered.subtracting(scored).isEmpty)
    }

    /// Which recordings claim a count is read from the files, so a new one fails until it is
    /// scored.
    @Test func everyQuotableCountedClaimHasBeenScored() throws {
        let quotable = try Recording.all
            .filter { recording in
                try recording.claims().contains { claim in
                    guard case let .counted(counted) = claim else { return false }
                    return !counted.botched
                }
            }
            .map(\.name)
            .filter { !noQuotableRate.contains($0) }

        #expect(Set(countedRuns.map(\.name)) == Set(quotable))
        #expect(countedRuns.count == quotable.count)
    }

    // MARK: - The counted runs

    /// Both numbers, always: a rate alone hides gestures nobody made firing at a bound count.
    @Test(arguments: countedRuns)
    func aCountedRunFiresWhatTheHandMadeAndWhatItDidNot(_ run: CountedRun) throws {
        let (recording, claim) = try countedClaim(of: run.name)
        let gesture = Gesture(fingers: claim.fingers, taps: claim.taps)
        let tally = try Replay.tally(of: recording)
        let fires = tally.gestures.count { $0 == gesture }
        let misfires = tally.offeredGestures.count { $0 != gesture }

        guard let defect = run.defect else {
            #expect(fires == run.fires)
            #expect(misfires == run.misfires)
            return
        }

        // A run waiting on a defect is held from both sides: worse than it was fails here.
        #expect(fires >= run.fires)
        #expect(misfires <= run.misfires)

        // Better is reported, not failed: a known issue that stops failing means the row wants
        // rewriting.
        withKnownIssue(defect) {
            #expect(fires == claim.times)
            #expect(misfires == 0)
        }
    }

    // MARK: - The runs that are not that shape

    /// A palm on the glass before the cohort opens is not in it, so it is excluded without being
    /// identified.
    @Test func thePalmIsExcludedWithoutBeingIdentifiedAndTheHeelPlantedRunLosesFourteen() throws {
        let tally = try Replay.tally(of: recording("3f-1t-palm-parked-5f-1t-heel-planted"))

        #expect(tally.streaks == [
            Streak(3, taps: 1, times: 20),  // three fingers ×20, palm parked on the glass

            Streak(1, taps: 1, times: 1),   // five fingers, heel planted: 6 of 20
            Streak(5, taps: 1, times: 2),
            Streak(1, taps: 1, times: 3),
            Streak(5, taps: 1, times: 1),
            Streak(1, taps: 1, times: 1),
            Streak(5, taps: 1, times: 1),
            Streak(1, taps: 1, times: 3),
            Streak(5, taps: 1, times: 2),
        ])
        #expect(tally.refusals == [RefusalKind(fingers: 5, reason: .staggeredLift): 14])
    }

    /// Excluded from every rate and kept whole, so a change breaking only this run cannot pass.
    @Test func theBotchedTripleRunFragments() throws {
        let tally = try Replay.tally(of: recording("3f-3t-botched"))

        #expect(tally.streaks == [
            Streak(3, taps: 3, times: 4),
            Streak(3, taps: 2, times: 1),
            Streak(3, taps: 3, times: 6),
            Streak(3, taps: 2, times: 1),
            Streak(3, taps: 1, times: 2),
            Streak(3, taps: 2, times: 1),
            Streak(3, taps: 3, times: 11),
        ])
    }

    /// A thumb already down stays out of the cohort; one that arrives with the fingers joins it.
    /// Refused rather than fired, which is the failure that costs a retap.
    @Test func aRestingThumbStaysOutOfTheCohortAndTheDoublesFireOverIt() throws {
        let tally = try Replay.tally(of: recording("4f-2t-thumb-resting"))

        #expect(tally.gestures.count { $0 == Gesture(fingers: 4, taps: 2) } == 18)
        #expect(tally.refusals[RefusalKind(fingers: 5, reason: .staggeredLift)] == 1)
        #expect(tally.offeredGestures.count { $0.fingers == 5 } == 0)
    }

    // MARK: - 27 triple taps

    /// The denominator is the recording's own claim, read back from the frames.
    @Test func theTripleRunFiresTwentyFiveOfTwentySeven() throws {
        let tally = try Replay.tally(of: recording("3f-3t-156x110-counted-after"))

        #expect(tally.streaks == [
            Streak(3, taps: 3, times: 16),

            Streak(3, taps: 1, times: 1),   // a triple broken by a two-contact middle tap
            Streak(2, taps: 1, times: 1),
            Streak(3, taps: 1, times: 1),

            Streak(3, taps: 3, times: 6),

            Streak(3, taps: 1, times: 1),   // and the same failure again
            Streak(2, taps: 1, times: 1),
            Streak(3, taps: 1, times: 1),

            Streak(3, taps: 3, times: 3),
            Streak(2, taps: 1, times: 1),   // the other trackpad, after the run had ended
        ])
    }

    @Test func noThreeFingerTapInTheTripleRunWasRefused() throws {
        let tally = try Replay.tally(of: recording("3f-3t-156x110-counted-after"))

        #expect(tally.offeredRefusals == 0)
    }

    /// Taps are timed from the moment the last contact leaves. Grouping here is the hand's, not the
    /// recogniser's, so the count can be evidence about the recogniser.
    @Test func aTripleTapFitsInsideTheMultiTapInterval() throws {
        let thresholds = Thresholds()
        let times = try Replay.tally(of: recording("3f-3t-156x110-counted-after")).accepted.map(\.time)
        let gaps = zip(times, times.dropFirst()).map { $1 - $0 }

        // Split between the two populations, where any value divides them identically.
        let insideABurst = gaps.filter { $0 < 0.400 }
        let betweenBursts = gaps.filter { $0 >= 0.400 }

        #expect(insideABurst.count == 54)                   // 27 triples, two gaps each
        #expect(betweenBursts.count == 27)

        #expect(insideABurst.min()! > 0.177)                // 177.8 ms reached
        #expect(insideABurst.max()! < 0.233)                // 232.7 ms reached
        #expect(betweenBursts.min()! > 0.555)               // 555.9 ms reached

        #expect(insideABurst.max()! < thresholds.multiTapInterval - 0.040)
    }

    // MARK: - The stretches performed for no gesture

    /// Selected by claim shape from the files, so a stretch claiming no protocol fails until
    /// scored.
    @Test func everyUncountedRecordingFiresOnlyWhatItsRowPermits() throws {
        let uncounted = try Recording.all.filter { recording in
            let claims = try recording.claims()
            return !claims.isEmpty && claims.allSatisfy { claim in
                guard case .uncounted = claim else { return false }
                return true
            }
        }

        #expect(Set(uncounted.map(\.name)) == Set(permittedFires.keys))
        for recording in uncounted {
            let fires = try Replay.tally(of: recording).offeredGestures.count
            #expect(fires == permittedFires[recording.name], "\(recording.name)")
        }
    }

    @Test func nothingTheProductOffersFiresAfterTheSilence() throws {
        let tally = try Replay.tally(of: recording("after-the-silence"))

        #expect(tally.offeredGestures.isEmpty)
        #expect(tally.gestures == [Gesture(fingers: 1, taps: 1)])
        #expect(tally.refusals == [
            RefusalKind(fingers: 2, reason: .neverLifted): 5,
            RefusalKind(fingers: 2, reason: .travelled): 1,
            RefusalKind(fingers: 1, reason: .travelled): 1,
        ])
    }

    // MARK: - 79 seconds of trying to break it

    @Test func theAdversarialSetRefusesFortyEightNearMisses() throws {
        let tally = try Replay.tally(of: recording("adversarial"))

        #expect(tally.offeredRefusals == 48)
    }

    /// Drumming three fingers is a three-finger tap, so this is a property of the gesture, not a
    /// defect.
    @Test func theOnlyThingTheAdversarialSetFiresIsOneDrummingBurst() throws {
        let tally = try Replay.tally(of: recording("adversarial"))

        #expect(tally.offeredGestures == [
            Gesture(fingers: 4, taps: 1), Gesture(fingers: 3, taps: 1), Gesture(fingers: 4, taps: 1), Gesture(fingers: 3, taps: 2),
            Gesture(fingers: 3, taps: 1), Gesture(fingers: 3, taps: 1), Gesture(fingers: 3, taps: 1), Gesture(fingers: 3, taps: 3),
        ])

        let taps = tally.offeredTaps
        #expect(taps.acceptances.count { $0.fingers == 3 } == 9)
        #expect(taps.acceptances.count { $0.fingers == 4 } == 2)
        #expect(taps.acceptances.filter { $0.fingers >= 5 }.isEmpty)

        // One burst, not scattered misfires.
        #expect((taps.last?.time ?? 0) - (taps.first?.time ?? 0) < 3.1)
    }

    // MARK: - The negatives that failed to be negative

    /// Silence here says nothing about the recogniser: this user's typing never touches the glass.
    @Test func typingAndTwoFingerScrollingFireNothing() throws {
        let tally = try Replay.tally(of: recording("typing-and-scrolling"))

        #expect(tally.gestures.isEmpty)
        #expect(tally.refusals == [
            RefusalKind(fingers: 2, reason: .neverLifted): 6,
            RefusalKind(fingers: 2, reason: .travelled): 2,
        ])
    }

    /// Counted claims no rate may be quoted from: something was on the glass throughout, so the
    /// count has no second witness.
    private let noQuotableRate: Set<String> = [
        "3f-1t-palm-parked-5f-1t-heel-planted",     // the glass never empties
        "4f-2t-thumb-resting",                      // the thumb never lifts
    ]

    private let permittedFires: [String: Int] = [
        "adversarial": 8,               // the drumming burst pinned above, and nothing else
        "typing-and-scrolling": 0,
        "after-the-silence": 0,
    ]
}

// MARK: - A run, and what the recogniser made of it

/// A counted run and its score, from three places: the claim's count, the frames' bursts and what
/// fired. A score is never taken from the thing being scored.
struct CountedRun: Sendable, CustomTestStringConvertible {
    /// The recording's filename stem, where its claim lives.
    let name: String
    let fires: Int
    /// Gestures at an offered finger count that are not the one the hand made.
    let misfires: Int
    /// The defect this run waits on, or nil where these numbers are the answer. With one named,
    /// `fires` is a floor and `misfires` a ceiling, and the suite reports when the defect is fixed.
    let defect: Comment?

    init(_ name: String, fires: Int, misfires: Int = 0, defect: Comment? = nil) {
        self.name = name
        self.fires = fires
        self.misfires = misfires
        self.defect = defect
    }

    var testDescription: String { "\(name): \(fires) fired" }
}

/// A finger that lifts and lands inside the land window gets a fresh number, so the cohort resolves
/// one contact too large: a five-finger tap builds a `6F` nobody made.
private let cohortMembership: Comment = "the cohort resolves larger than the hand"

/// Read from the file rather than restated, so a person's count is written down in one place.
private func countedClaim(of name: String) throws -> (recording: Recording, claim: Claim.Counted) {
    let named = try recording(name)
    let counted = try named.claims().compactMap { claim -> Claim.Counted? in
        guard case let .counted(counted) = claim else { return nil }
        return counted
    }
    return (named, try #require(counted.first, "\(name) claims no count"))
}

private func recording(_ name: String) throws -> Recording {
    try #require(Recording.named(name), "\(name)")
}

private let countedRuns: [CountedRun] = [
    CountedRun("3f-1t", fires: 20),
    CountedRun("4f-1t", fires: 20),
    CountedRun("5f-1t", fires: 20),
    CountedRun("3f-1t-156x110", fires: 20),
    CountedRun("5f-1t-156x110", fires: 20),
    CountedRun("4f-1t-156x110", fires: 20),

    // The unfinished run: seven of seven is still a claim.
    CountedRun("4f-1t-156x110-unfinished", fires: 7),

    // The one broken triple's third tap came long after the second: the hand stumbled.
    CountedRun("3f-2t-palm-parked", fires: 20),
    CountedRun("4f-2t", fires: 20),
    CountedRun("4f-3t", fires: 20),
    CountedRun("3f-3t", fires: 19, misfires: 2),

    // Two triples broke on a two-contact middle tap, each shedding the single taps beside it.
    CountedRun("3f-3t-156x110-counted-after", fires: 25, misfires: 4),

    // At five fingers nothing was refused: accepted taps built gestures the hand never made.
    CountedRun("5f-2t", fires: 10, misfires: 9, defect: cohortMembership),
    CountedRun("5f-3t", fires: 3, misfires: 23, defect: cohortMembership),
]
