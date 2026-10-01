import Testing

import Recognition
import Recordings

/// What a recording can hold that `Replay` will not read: each stops the run, since a skipped line
/// is a miscount nothing announces.
@Suite struct ReplayTests {
    /// Pinned on a trackpad that is not the corpus one, so defaulting the size could not pass.
    @Test func aReplayedSampleCarriesTheSizeFromTheTrackpadLine() throws {
        let events = try Replay.of("fixture-trackpad-of-another-size")

        let samples = events.flatMap(\.samples)
        #expect(!samples.isEmpty)
        #expect(samples.allSatisfy { $0.size == Size(millimetresWide: 120, high: 80) })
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
