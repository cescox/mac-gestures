import Foundation

extension Listening {
    /// What the app is doing, as the menu and the menu bar icon say it: the state's name, except
    /// that a grant limited to chosen apps says what is missing, since macOS then drops every
    /// click and key the app sends.
    var status: String {
        guard state == .permissionMissing, permission.answer == .chosenAppsOnly else {
            return state.name
        }
        return String(
            localized: "Needs every app, not only the ones you chose",
            comment: """
                Under the app's name at the top of the status-bar menu, beside the switch, and \
                spoken after the app's name as the menu bar icon's description, when the person \
                chose Choose Apps in System Settings: macOS then drops what the app sends, so it \
                works in none. The menu item below offers the remedy.
                """)
    }
}

extension Listening.State {
    /// One line per state, the one mapping the menu and the menu bar icon share.
    var name: String {
        switch self {
        case .switchedOff:
            return String(
                localized: "Off",
                comment: """
                    That the app is switched off. Under the app's name at the top of the \
                    status-bar menu beside the switch, and spoken after the app's name as the menu \
                    bar icon's description. The app is not watching the trackpad because the \
                    person turned it off — this is not a fault and nothing offers a remedy.
                    """
            )
        case .permissionMissing:
            return String(
                localized: "Not seeing your trackpad",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, and \
                    spoken after the app's name as the menu bar icon's description, while macOS is \
                    not allowing the app to watch the trackpad, whether the app is switched on or \
                    off. The menu item directly below offers the remedy, so this one only names \
                    what is wrong.
                    """
            )
        case .notStarted:
            return String(
                localized: "Starting…",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, \
                    when the app is switched on and allowed but its trackpad tap did not start. \
                    Rare, and retried, so the line usually replaces itself.
                    """
            )
        case .watching:
            return String(
                localized: "Watching your trackpad",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, \
                    when the app is on and working. Says what the app is doing rather than that it \
                    is "on", which the switch beside it already shows.
                    """
            )
        }
    }
}
