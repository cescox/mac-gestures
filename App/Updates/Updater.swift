import Foundation

/// What `Updates` asks of the updater: Sparkle in the app, a stand-in in a test.
@MainActor
protocol Updater: AnyObject {
    /// Whether new versions are checked for and installed unasked; nil until the person answers.
    var isAutomatic: Bool? { get set }
    /// Whether a check can start now: not while one runs, and never in a build that does not update.
    var canCheck: Bool { get }
    /// Whether an update can replace the app where it is: not where it was downloaded, which macOS
    /// runs from a read-only copy, nor on a disk image.
    var canReplaceApp: Bool { get }
    /// When a check last ended, whatever it found; nil before the first.
    var lastCheck: Date? { get }
    /// Checks now, and shows what it finds, including that the app is up to date.
    func check()
    /// Told each time a check ends, scheduled or asked for.
    var whenChecked: (@MainActor () -> Void)? { get set }
    /// Handed the installation of an update that has downloaded, to run when nobody is using the
    /// app. Installing relaunches it.
    var whenReady: ((@escaping @MainActor () -> Void) -> Void)? { get set }
}
