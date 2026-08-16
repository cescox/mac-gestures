import Foundation
import Frames
import Recordings
import Testing

/// Contact on the glass: what a burst is, then what the recordings hold.
///
/// This target cannot reach a recogniser, so these counts are a second witness, not an echo.
@Suite struct BurstTests {
    // MARK: - What a burst is

    @Test func aBurstOpensWhereSomethingLandsAndClosesWhereItAllLifts() {
        let bursts = Burst.read(from: [
            frame(at: 0, [down(1), down(2), down(3)]),
            frame(at: 0.070, [up(1), up(2), up(3)]),
        ])

        #expect(bursts.count == 1)
        #expect(bursts.first?.contacts == 3)
        #expect(bursts.first?.began == 0)
        #expect(bursts.first?.ended == 0.070)
    }

    /// The most that were ever down together: a late contact is in the burst, and judging it out of
    /// the tap is the recogniser's call.
    @Test func aBurstCountsTheMostContactsDownAtOnce() {
        let bursts = Burst.read(from: [
            frame(at: 0, [down(1)]),
            frame(at: 0.020, [down(1), down(2), down(3)]),
            frame(at: 0.040, [down(1), up(2), down(3)]),
            frame(at: 0.060, [up(1), up(3)]),
        ])

        #expect(bursts.map(\.contacts) == [3])
    }

    /// Merged, these five contacts would read as one five-contact burst nobody made.
    @Test func twoTrackpadsBurstSeparatelyEvenWhileTheyOverlap() {
        let bursts = Burst.read(from: [
            frame(at: 0, on: 1, [down(1), down(2)]),
            frame(at: 0.010, on: 2, [down(3), down(4), down(5)]),
            frame(at: 0.070, on: 1, [up(1), up(2)]),
            frame(at: 0.080, on: 2, [up(3), up(4), up(5)]),
        ])

        #expect(bursts.map(\.contacts) == [2, 3])
        #expect(bursts.map(\.trackpad.value) == [1, 2])
    }

    /// A burst still down when the frames stop is kept: dropping it would lose contact that
    /// happened.
    @Test func aBurstStillDownWhenTheFramesStopRunsToTheLastOfThem() {
        let bursts = Burst.read(from: [
            frame(at: 0, [down(1), down(2)]),
            frame(at: 0.500, [down(1), down(2)]),
        ])

        #expect(bursts.map(\.contacts) == [2])
        #expect(bursts.first?.ended == 0.500)
    }

    @Test func nothingOnTheGlassIsNoBursts() {
        #expect(Burst.read(from: []).isEmpty)
        #expect(Burst.read(from: [frame(at: 0, [up(1)])]).isEmpty)
    }

    // MARK: - What the recordings hold

    /// On the claimed trackpad, every burst of two or more contacts is one of the claim's taps; a
    /// lone contact is never one.
    @Test func theGlassCountsEveryClaimTheRecordingsMake() throws {
        for recording in Recording.all where !glassCannotCount.contains(recording.name) {
            let claims = try #require(try recording.declaration(), "\(recording.name)").claims
            let bursts = try Burst.read(from: recording.frames())

            for case let .counted(counted) in claims where !counted.botched {
                let showing = Set(bursts.filter { $0.contacts == counted.fingers }.map(\.trackpad))
                #expect(showing.count == 1, "\(recording.name)")
                let trackpad = try #require(showing.first, "\(recording.name)")

                let taps = bursts.count { $0.trackpad == trackpad && $0.contacts >= 2 }
                #expect(taps == counted.bursts, "\(recording.name)")
            }
        }
    }

    /// Something was on the glass throughout, so the file is one burst and the frames cannot count
    /// its taps.
    @Test func aParkedPalmLeavesTheGlassWithNothingToCount() throws {
        let bursts = try Burst.read(from: recording("3f-1t-palm-parked-5f-1t-heel-planted").frames())

        #expect(bursts.count == 1)
        #expect(bursts.first?.contacts == 6)    // three fingers and a palm reading as three
    }

    /// The resting thumb is down before the fingers arrive, so one burst holds the whole stretch of
    /// tapping.
    @Test func aRestingThumbLeavesTheGlassUnableToCountTheDoubles() throws {
        let bursts = try Burst.read(from: recording("4f-2t-thumb-resting").frames())

        #expect(bursts.count { $0.contacts >= 4 } == 4)     // forty, if the glass could see them
        #expect(bursts.count == 63)
    }

    /// Two of the bursts have two contacts, not three: the two triples that broke.
    @Test func theTripleRunHoldsEightyOneBurstsOnTheTrackpadItWasTappedOn() throws {
        let bursts = try Burst.read(from: recording("3f-3t-156x110-counted-after").frames())
        let tapped = bursts.filter { $0.trackpad == TrackpadNumber(value: 2) }

        #expect(tapped.count == 81)                         // 27 triples × 3 taps
        #expect(tapped.count { $0.contacts == 3 } == 79)
        #expect(tapped.count { $0.contacts == 2 } == 2)     // the two that came up short
        #expect(tapped.count { $0.contacts > 3 } == 0)
    }

    /// The botched run fragmented, and the frames say so: a reading of the glass, not the
    /// recogniser.
    @Test func theBotchedTripleRunPutSeventyOneTapsOnTheGlass() throws {
        let bursts = try Burst.read(from: recording("3f-3t-botched").frames())

        #expect(bursts.count == 71)
    }

    /// The recordings whose claims rest on the person alone: something was on the glass throughout,
    /// so bursts cannot count their taps.
    private let glassCannotCount: Set<String> = [
        "3f-1t-palm-parked-5f-1t-heel-planted",     // the glass never empties — one burst of six
        "4f-2t-thumb-resting",                      // the thumb never lifts
    ]
}

private func recording(_ name: String) throws -> Recording {
    try #require(Recording.named(name), "\(name)")
}

// MARK: - Frames written by hand

private func frame(at time: TimeInterval, on trackpad: Int = 1, _ contacts: [Contact]) -> Frame {
    Frame(
        trackpad: TrackpadNumber(value: trackpad),
        size: Size(millimetresWide: 157, high: 97),
        time: time,
        contacts: contacts
    )
}

private func down(_ number: Int) -> Contact { contact(number, phase: .down) }
private func up(_ number: Int) -> Contact { contact(number, phase: .lifted) }

private func contact(_ number: Int, phase: Contact.Phase) -> Contact {
    Contact(number: ContactNumber(value: number), position: Point(x: 0.5, y: 0.6), phase: phase)
}
