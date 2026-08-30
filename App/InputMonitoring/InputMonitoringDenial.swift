import AppKit
import Foundation

extension InputMonitoring {
    /// macOS not granting Input Monitoring, while the app is switched on and wants it; switched off
    /// is not a denial. Read off `Listening` and `InputMonitoring` on every draw, never stored.
    /// Turned off after being allowed, this process keeps the permission until it quits, so the
    /// words must say the app goes on working.
    enum Denial {
        case notAllowed
        case turnedOff

        var words: String {
            switch self {
            case .notAllowed:
                String(
                    localized: "\(Bundle.main.name) can't see your taps yet",
                    comment: """
                        Shown while macOS has not allowed the app to see taps — in the status-bar \
                        menu, and as the banner across the settings window. Says nothing about \
                        the app seeing taps inside its own window: on a first launch it has created \
                        no tap at all, and this one line has to be true either way. %@ is the app's name.
                        """
                )
            case .turnedOff:
                String(
                    localized: "Input Monitoring was turned off",
                    comment: """
                        Shown after the permission was turned off in System Settings while the app \
                        was running — in the status-bar menu, and as the banner across the \
                        settings window. The app keeps working until it quits, so this says what \
                        happened rather than that the app stopped.
                        """
                )
            }
        }

        /// The line under it, where there is one. Both are true only while the switch is on; only
        /// the banner shows either.
        var detail: String? {
            switch self {
            case .notAllowed:
                String(
                    localized: "It only sees taps in its own window",
                    comment: """
                        Under "%@ can't see your taps yet", in the banner across the settings \
                        window: what an app nobody has allowed can still do. It states the \
                        consequence rather than the remedy, because the button that goes with it \
                        is the remedy.
                        """
                )
            case .turnedOff:
                String(
                    localized: "\(Bundle.main.name) won't see taps the next time it starts",
                    comment: """
                        Under "Input Monitoring was turned off", in the banner across the \
                        settings window. The app keeps the permission until this quits, so it is \
                        still working and the line above this one says so — this is the deadline, \
                        and the only place it is said. "Starts" rather than "is opened" because \
                        quitting, rebooting and logging out all reach it. %@ is the app's name.
                        """
                )
            }
        }
    }

    /// What is wrong with the permission, whatever the switch says; nil when nothing is. About
    /// setup, where `denial(whileOn:)` is about this moment.
    @MainActor var denial: Denial? {
        guard !isGranted else { return nil }
        return isHeld ? .turnedOff : .notAllowed
    }

    /// The same, and silent while the app is switched off.
    @MainActor func denial(whileOn listening: Listening) -> Denial? {
        listening.isOn ? denial : nil
    }

    /// What the button says: one sentence for both denials, naming what the person gets. Here, not
    /// on `Denial`, because `PermissionSheet` offers the button without holding a denial.
    static var remedy: String {
        String(
            localized: "Allow Input Monitoring…",
            comment: """
                The button beside a denial line in the status-bar menu and the banner, and the \
                default button on the sheet that asks for the permission. Named as System Settings \
                names the permission, so it can be found there. The ellipsis is honest: pressing \
                it raises the system's own dialog, or opens System Settings.
                """
        )
    }

    /// What pressing that button does. macOS raises its permission dialog once per process, when a
    /// tap is created, so a first launch creates the tap here; after that only System Settings is
    /// left. A switched-off app takes the pane too: it creates no tap, and `attempt` does nothing
    /// while off.
    @MainActor static func allow(
        _ listening: Listening,
        openingThePane open: (URL) -> Void = { _ = NSWorkspace.shared.open($0) }
    ) {
        if listening.isOn, !listening.isListening {
            listening.attempt()
        } else {
            open(pane)
        }
    }

    /// Where somebody is sent when there is no dialog left to raise: the legacy preference-pane
    /// identifier, which macOS keeps wired to the modern pane back to the oldest macOS supported.
    /// Force-unwrapped: one that will not parse fails on first use, in testing.
    private static let pane = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    )!
}
