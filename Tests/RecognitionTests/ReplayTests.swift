import Testing

import Recognition

/// What a recording can hold that `Replay` will not read: each stops the run, since a skipped line
/// is a miscount nothing announces.
@Suite struct ReplayTests {
    /// A reader that skipped what it could not place would replay no events and score a clean
    /// nothing.
    @Test func aReportThatNamesNoTrackpadStopsTheRun() {
        do {
            _ = try Replay.of("a-report-without-a-trackpad")
            Issue.record("the file replayed instead of being refused")
        } catch Replay.Unreadable.reportWithoutATrackpad {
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
