import Foundation
import Testing

/// The process the app puts the permission question to, run for real. Which answer comes back for
/// the app is the UI suite's to see: only a child of the sandboxed app is answered for it.
@Suite struct PermissionCheckerTests {
    @Test func anExitStatusOfZeroIsAYes() async {
        #expect(await PermissionChecker.check(executable: URL(fileURLWithPath: "/usr/bin/true")) == true)
    }

    @Test func anyOtherStatusIsANo() async {
        #expect(await PermissionChecker.check(executable: URL(fileURLWithPath: "/usr/bin/false")) == false)
    }

    /// Nothing has been learned, so the caller keeps its last answer.
    @Test func aCheckThatCannotRunAnswersNothing() async {
        #expect(await PermissionChecker.check(executable: URL(fileURLWithPath: "/no/such/check")) == nil)
    }

    /// The app's own check, run from outside the app's sandbox: it has no sandbox to inherit, and
    /// macOS kills it as it starts. A check that died has learned nothing either.
    @Test func aCheckThatDiesAnswersNothing() async throws {
        let app = try #require(
            ProcessInfo.processInfo.environment["APP_UNDER_TEST"], "no app given: run ./scripts/test.sh")
        let check = URL(fileURLWithPath: app).appending(path: "Contents/MacOS/PermissionCheck")

        #expect(await PermissionChecker.check(executable: check) == nil)
    }
}
