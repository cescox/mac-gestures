import Testing

/// What `Replay` adds to reading a file: an unknown name stops the run rather than scoring nothing.
@Suite struct ReplayTests {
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
