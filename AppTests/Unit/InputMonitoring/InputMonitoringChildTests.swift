import Foundation
import Testing

/// The child process the app puts the permission question to, run for real. That an answer comes
/// back is the claim, never which: under `xctest` the child is attributed to the test runner, so
/// its permission says nothing about this app.
@Suite struct InputMonitoringChildTests {
    /// Handed to `Bundle(for:)`, the only way to ask where a test is running from.
    private final class Anchor {}

    /// The app's binary, beside the test bundle. One that is missing is a broken build, so these
    /// fail rather than skip.
    private static let executable = Bundle(for: Anchor.self).bundleURL
        .deletingLastPathComponent()
        .appending(path: "\(name).app/Contents/MacOS/\(name)")

    private static let name = Bundle(for: Anchor.self).name

    /// The child answers, and stops: one that fell through to `NSApplication` would put up a second
    /// menu bar item and never answer.
    @Test func askingTheAppsOwnBinaryComesBackWithAnAnswer() async {
        let answer = await InputMonitoringChild.ask(executable: Self.executable)

        #expect(answer != nil, "nothing answered at \(Self.executable.path())")
    }

    /// A child that could not be run is not a refusal: the caller keeps its last answer.
    @Test func askingABinaryThatIsNotThereAnswersNothing() async {
        let missing = Self.executable.deletingLastPathComponent().appending(path: "NotABinary")

        let answer = await InputMonitoringChild.ask(executable: missing)

        #expect(answer == nil)
    }
}
