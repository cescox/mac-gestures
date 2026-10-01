import Testing

import Recognition
import Recordings

/// What a recording can hold that `Replay` will not read: each stops the run, since a skipped line
/// is a miscount nothing announces.
@Suite struct ReplayTests {
    /// Pinned on a trackpad that is not the corpus one, so defaulting the size could not pass.
    @Test func aReplayedSampleCarriesTheSizeFromTheTrackpadLine() throws {
        let events = try Replay.of("fixture-trackpad-of-another-size")

        let samples = events.flatMap { event -> [Sample] in
            guard case let .samples(samples, _) = event else { return [] }
            return samples
        }
        #expect(!samples.isEmpty)
        #expect(samples.allSatisfy { $0.size == Size(millimetresWide: 120, high: 80) })
    }

    /// A press in a recording reaches the engine where it was recorded: the same file without it is
    /// a tap.
    @Test func aReplayedPressMakesItsHandNeverATap() throws {
        let events = try Replay.of("fixture-three-fingers-pressed")

        func outcomes(of events: [Replay.Event]) -> [Outcome] {
            var recogniser = Recogniser(thresholds: Thresholds())
            var outcomes: [Outcome] = []
            for event in events {
                switch event {
                case let .samples(samples, at): outcomes += recogniser.read(samples, at: at)
                case let .press(at): recogniser.pressed(at: at)
                }
            }
            return outcomes + recogniser.everythingStillOwed()
        }
        let withoutThePress = events.filter { if case .press = $0 { false } else { true } }

        #expect(!outcomes(of: withoutThePress).isEmpty)
        #expect(outcomes(of: events).isEmpty)
    }

    /// A reader that skipped what it could not place would replay no events and score a clean
    /// nothing.
    @Test func aReportThatNamesNoTrackpadStopsTheRun() {
        do {
            _ = try Replay.of("fixture-report-without-a-trackpad")
            Issue.record("the file replayed instead of being refused")
        } catch Recording.Reader.Unreadable.line(2) {
            // As it should.
        } catch {
            Issue.record("refused for the wrong reason: \(error)")
        }
    }

    @Test func aRecordingTheSuiteDoesNotCarryStopsTheRun() {
        do {
            _ = try Replay.of("no-such-recording")
            Issue.record("a missing recording replayed")
        } catch Replay.Unreadable.noSuchRecording {
            // As it should.
        } catch {
            Issue.record("refused for the wrong reason: \(error)")
        }
    }
}
