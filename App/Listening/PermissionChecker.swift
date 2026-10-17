import Foundation

/// Checks the permission from a process macOS has not yet made up its mind about: the app spawns a
/// short-lived copy of itself, which reads the permission and exits with the answer as its status.
///
/// A process reads the permission honestly once, at launch, and the answer is then fixed for its
/// life. A child is answered afresh, and TCC credits its question to the app. The flag is spelled
/// here for parent and child alike: a second spelling would be a child that starts the whole app.
enum PermissionChecker {
    /// What the parent passes and the child looks for.
    static let flag = "--check-permission"

    /// In the child: answers with the exit status and never returns. Called as the first statement
    /// of `MainApp.init()`, before any scene exists, since a child that reached the scene would put
    /// up a second menu bar item.
    static func answerIfAsked() {
        guard CommandLine.arguments.contains(flag) else { return }
        exit(AccessibilityPermission.readTheSystem() ? 0 : 1)
    }

    /// In the parent: what macOS would tell a process that has just started, off the main thread.
    /// Nil when the child could not be run, which is not an answer: the caller keeps what it last
    /// knew.
    static func check(executable: URL = Bundle.main.executableURL!) async -> Bool? {
        await Task.detached {
            let child = Process()
            child.executableURL = executable
            child.arguments = [flag]
            do {
                try child.run()
            } catch {
                return nil
            }
            child.waitUntilExit()
            return child.terminationStatus == 0
        }.value
    }
}
