import Foundation
import Frames
import Recogniser
import Recordings
import Scoring
import Testing

/// Whether each threshold sits mid-band or on a cliff edge: pools a whole sitting's accepted taps
/// and asks how far a constant could move before anything a person did changed.
@Suite struct ThresholdsTests {
    /// Headroom for three of the five thresholds. The interval has its own test; the land window
    /// decides membership before anything is judged, so a cohort records no landing spread.
    @Test func acceptedTapsClearEveryThresholdACohortIsJudgedBy() throws {
        let thresholds = Thresholds()
        let taps = try offeredTaps(of: theFirstSitting())

        #expect(taps.count == 244)

        // Not close: the cap sits in a wide gap below the nearest refused swipe.
        let travel = taps.map(\.maxTravel)
        #expect(travel.min()! == 0)
        #expect(travel.max()! < 3.7)                        // 3.66 mm reached, cap 8 mm
        #expect(thresholds.travelCap == 8)

        let duration = taps.map(\.duration)
        #expect(duration.min()! > 0.040)                    // 40.3 ms
        #expect(duration.max()! < 0.1760)                   // 175.99 ms reached, cap 400 ms
        #expect(thresholds.tapWindow == 0.400)

        // The binding one, and the only one that has refused a tap a person meant.
        let liftSpread = taps.map(\.liftSpread)
        #expect(liftSpread.min()! == 0)
        #expect(liftSpread.max()! < 0.055)                  // 54.2 ms reached, window 80 ms
        #expect(thresholds.liftWindow == 0.080)
    }

    /// Footprint alone separates the finger counts, so no threshold is needed to tell them apart.
    @Test func theFingerCountsAreSeparatedByFootprintAlone() throws {
        let taps = try offeredTaps(of: theFirstSitting())
        func span(of fingers: Int) -> [Millimetres] {
            taps.filter { $0.fingers == fingers }.map(\.span).sorted()
        }

        #expect(span(of: 3).first! > 45 && span(of: 3).last! < 54)
        #expect(span(of: 4).first! > 63 && span(of: 4).last! < 70)
        #expect(span(of: 5).first! > 91 && span(of: 5).last! < 114)

        #expect(span(of: 3).last! < span(of: 4).first!)
        #expect(span(of: 4).last! < span(of: 5).first!)
    }

    /// Refusals cannot depend on the multi-tap interval: it only governs how accepted taps group.
    @Test func noRefusalDependsOnTheMultiTapInterval() throws {
        var asRecorded = Thresholds()
        asRecorded.multiTapInterval = 0.250

        for recording in try theFirstSitting() {
            let atRecorded = try Replay.tally(of: recording, thresholds: asRecorded)
            let atChosen = try Replay.tally(of: recording)
            #expect(atRecorded.refusals == atChosen.refusals, "\(recording.name)")
        }
    }

    /// The interval has room on both sides. Past either edge something breaks: a triple fragments
    /// below, and above two single taps merge into a double nobody made, the worse failure.
    @Test func theMultiTapIntervalHasRoomOnBothSidesOfIt() throws {
        func triples(at interval: TimeInterval) throws -> Int {
            try tally(of: recording("3f-3t-156x110-counted-after"), at: interval)
                .gestures.count { $0 == Gesture(fingers: 3, taps: 3) }
        }
        func aFiveFingerDouble(at interval: TimeInterval) throws -> Bool {
            try tally(of: recording("5f-1t-156x110"), at: interval)
                .gestures.contains(Gesture(fingers: 5, taps: 2))
        }

        #expect(Thresholds().multiTapInterval > 0.225)
        #expect(Thresholds().multiTapInterval < 0.435)

        #expect(try triples(at: 0.225) == 25)
        #expect(try triples(at: 0.435) == 25)
        #expect(try triples(at: 0.224) == 24)

        #expect(try !aFiveFingerDouble(at: 0.435))
        #expect(try aFiveFingerDouble(at: 0.436))
    }

    /// Prices widening the lift window: it recovers the heel-planted refusals and costs false
    /// fires.
    @Test func wideningTheLiftWindowRecoversTheHeelPlantedRunAndCostsTwoFalseFires() throws {
        var forgiving = Thresholds()
        forgiving.liftWindow = 0.200

        let heelPlanted = try recording("3f-1t-palm-parked-5f-1t-heel-planted")
        let strict = try Replay.tally(of: heelPlanted)
        let loosened = try Replay.tally(of: heelPlanted, thresholds: forgiving)
        #expect(strict.offeredTaps.acceptances.count { $0.fingers == 5 } == 6)
        #expect(loosened.offeredTaps.acceptances.count { $0.fingers == 5 } == 20)
        #expect(loosened.refusals.isEmpty)

        let provoked = try recording("adversarial")
        let provocation = try Replay.tally(of: provoked)
        let loosenedProvocation = try Replay.tally(of: provoked, thresholds: forgiving)
        #expect(loosenedProvocation.offeredGestures.count
            == provocation.offeredGestures.count + 2)
    }

    // MARK: - Reading several recordings at once

    private func tally(of recording: Recording, at interval: TimeInterval) throws -> Tally {
        var thresholds = Thresholds()
        thresholds.multiTapInterval = interval
        return try Replay.tally(of: recording, thresholds: thresholds)
    }

    /// Pooled across recordings, so cutting a sitting into files does not cost a sweep its
    /// population.
    private func offeredTaps(of recordings: [Recording]) throws -> [CohortMetrics] {
        try recordings.flatMap { try Replay.tally(of: $0).offeredTaps.acceptances }
    }
}

/// Everything cut from the first sitting, read from the declarations so a new recording joins the
/// sweep.
private func theFirstSitting() throws -> [Recording] {
    try Recording.cut(from: "counted-taps")
}

private func recording(_ name: String) throws -> Recording {
    try #require(Recording.named(name), "\(name)")
}
