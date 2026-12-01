import Foundation

/// Checks the permission from a process macOS has not yet made up its mind about: the app runs
/// `PermissionCheck`, a tool beside its executable, which answers with its exit status.
///
/// A process reads the permission honestly once, at launch, and the answer is then fixed for its
/// life. A child is answered afresh, and TCC credits its question to the app.
enum PermissionChecker {
    /// What macOS would tell a process that has just started, off the main thread. Nil when the
    /// check could not run or died before answering, which is not an answer: the caller keeps what
    /// it last knew.
    static func check(
        executable: URL? = Bundle.main.url(forAuxiliaryExecutable: "PermissionCheck")
    ) async -> Bool? {
        guard let executable else { return nil }
        return await Task.detached {
            let child = Process()
            child.executableURL = executable
            do {
                try child.run()
            } catch {
                return nil
            }
            child.waitUntilExit()
            guard child.terminationReason == .exit else { return nil }
            return child.terminationStatus == 0
        }.value
    }
}
