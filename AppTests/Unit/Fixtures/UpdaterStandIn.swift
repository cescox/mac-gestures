import Foundation

/// The updater, as a test drives it: an answer it holds, checks it counts, and an update it can be
/// told has downloaded.
@MainActor
final class UpdaterStandIn: Updater {
    var isAutomatic: Bool?
    var canCheck = true
    var canReplaceApp = true
    var lastCheck: Date?
    var whenReady: ((@escaping @MainActor () -> Void) -> Void)?
    var whenChecked: (@MainActor () -> Void)?

    private(set) var checks = 0
    /// How many times an update handed over by `download()` was installed.
    private(set) var installs = 0

    init(isAutomatic: Bool? = nil) {
        self.isAutomatic = isAutomatic
    }

    func check() {
        checks += 1
    }

    /// A check has ended at `date`, as Sparkle reports one, whatever it found.
    func finishCheck(at date: Date) {
        lastCheck = date
        whenChecked?()
    }

    /// An update has downloaded and waits to be installed, as Sparkle reports one.
    func download() {
        whenReady? { [weak self] in self?.installs += 1 }
    }
}
