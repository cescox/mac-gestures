import Foundation
import Testing

/// The process the app puts the permission question to, run for real. That an answer comes back
/// is the claim, never which: under `xctest` it is attributed to the runner, not to the app.
@Suite struct PermissionCheckerTests {
    /// The binary of the build `scripts/test.sh` names; a run given none fails rather than skips.
    private static let executable = ProcessInfo.processInfo.environment["APP_UNDER_TEST"].map {
        URL(fileURLWithPath: $0).appending(path: "Contents/MacOS/\(name)")
    }

    private static let name = Bundle.tests.name

    /// It reads the permission and exits 0 or 1 without reaching AppKit; falling through to
    /// `NSApplication` would put up a second menu bar item and never answer.
    @Test func askingTheAppsOwnBinaryComesBackWithAnAnswer() async throws {
        let executable = try #require(Self.executable, "no app given: run ./scripts/test.sh")

        let answer = await PermissionChecker.check(executable: executable)

        #expect(answer != nil, "nothing answered at \(executable.path())")
    }

    /// Nothing has been learned, so the caller keeps its last answer.
    @Test func askingABinaryThatIsNotThereAnswersNothing() async throws {
        let missing = try #require(Self.executable, "no app given: run ./scripts/test.sh")
            .deletingLastPathComponent().appending(path: "NotABinary")

        let answer = await PermissionChecker.check(executable: missing)

        #expect(answer == nil)
    }
}
