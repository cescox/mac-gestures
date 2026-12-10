import Foundation
import Sparkle

/// Sparkle, as the app's `Updater`. Its own windows show only for a check the person asked for:
/// a scheduled update downloads silently and is handed to `Updates` to install.
@MainActor
final class SparkleUpdater: NSObject, Updater {
    var whenReady: ((@escaping @MainActor () -> Void) -> Void)?
    var whenChecked: (@MainActor () -> Void)?

    /// Built in `init`, after `self` exists to be its delegate.
    private var controller: SPUStandardUpdaterController!

    /// Unstarted, it never checks: the switch still reads and writes the answer.
    init(starts: Bool) {
        super.init()
        controller = SPUStandardUpdaterController(
            startingUpdater: starts, updaterDelegate: self, userDriverDelegate: nil)
    }

    private var updater: SPUUpdater { controller.updater }

    var isAutomatic: Bool? {
        // Sparkle stores the answer under this key once there is one, and reads its absence as
        // nobody having answered.
        get {
            UserDefaults.standard.object(forKey: "SUEnableAutomaticChecks") is Bool
                ? updater.automaticallyChecksForUpdates : nil
        }
        set {
            updater.automaticallyChecksForUpdates = newValue ?? false
            updater.automaticallyDownloadsUpdates = newValue ?? false
        }
    }

    var canCheck: Bool { updater.canCheckForUpdates }

    /// What Sparkle checks before every check, read the same way.
    var canReplaceApp: Bool {
        let values = try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey])
        return values?.volumeIsReadOnly != true
    }

    var lastCheck: Date? { updater.lastUpdateCheckDate }

    func check() {
        controller.checkForUpdates(nil)
    }
}

extension SparkleUpdater: SPUUpdaterDelegate {
    /// Never Sparkle's own prompt: onboarding asks.
    func updaterShouldPromptForPermissionToCheck(forUpdates updater: SPUUpdater) -> Bool {
        false
    }

    func updater(
        _ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck,
        error: (any Error)?
    ) {
        whenChecked?()
    }

    /// Taken over, so the update installs once nobody is using the app rather than only at quit.
    /// Sparkle still installs it at quit, and checks nothing until it is installed.
    func updater(
        _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        guard let whenReady else { return false }
        whenReady { immediateInstallHandler() }
        return true
    }
}
