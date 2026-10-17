import Foundation
import Testing

/// The process the app puts the permission question to, run for real. That an answer comes back
/// is the claim, never which: under `xctest` it is attributed to the runner, not to the app.
@Suite struct PermissionCheckerTests {
    /// The app's binary, beside the test bundle; a missing one is a broken build, so these fail
    /// rather than skip.
    private static let executable = Bundle.tests.bundleURL
        .deletingLastPathComponent()
        .appending(path: "\(name).app/Contents/MacOS/\(name)")

    private static let name = Bundle.tests.name

    /// It reads the permission and exits 0 or 1 without reaching AppKit; falling through to
    /// `NSApplication` would put up a second menu bar item and never answer.
    @Test func askingTheAppsOwnBinaryComesBackWithAnAnswer() async {
        let answer = await PermissionChecker.check(executable: Self.executable)

        #expect(answer != nil, "nothing answered at \(Self.executable.path())")
    }

    /// Nothing has been learned, so the caller keeps its last answer.
    @Test func askingABinaryThatIsNotThereAnswersNothing() async {
        let missing = Self.executable.deletingLastPathComponent().appending(path: "NotABinary")

        let answer = await PermissionChecker.check(executable: missing)

        #expect(answer == nil)
    }
}
