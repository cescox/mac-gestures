import Foundation

/// An action's name as a row shows it: *Copy*, *Right Option*, *Calculator*, *apple.com/macos*.
extension Action {
    /// The action as its row shows it. Only a key combination asks the preset list, so the list can
    /// be built from the other actions' names.
    @MainActor var name: String {
        switch self {
        case let .press(.keyCombination(combination)):
            OfferedActions.offer(binding: self)?.name ?? combination.symbols
        case let .press(.modifier(modifier)): modifier.name
        case let .press(.mediaKey(key)): key.name
        case .press(.middleButton):
            String(
                localized: "Middle Click",
                comment: "Action: the middle mouse button, which no trackpad has.")
        case let .launch(.shortcut(name)): name
        // What the Finder calls it, since file name and displayed name differ under localisation.
        // Gone, the file's name without *.app* is the nearest thing.
        case let .launch(.app(url)):
            Launch.appExists(at: url)
                ? FileManager.default.displayName(atPath: url.path)
                : url.deletingPathExtension().lastPathComponent
        case let .launch(.webAddress(url)): Self.site(of: url)
        }
    }

    /// An address as a person names it: the host without *www.*, and the first path component,
    /// which tells two pages of one site apart.
    private static func site(of url: URL) -> String {
        guard var host = url.host() else { return url.absoluteString }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return url.pathComponents.dropFirst().first.map { "\(host)/\($0)" } ?? host
    }
}

extension Action {
    /// What chooses an action is called, in a gesture's sheet and on onboarding.
    static let title = String(
        localized: "Action",
        comment: """
            Title of the row holding the pop-up that chooses what a gesture does: in a gesture's \
            sheet, and on onboarding's first-gesture step.
            """)

    /// What the action does, in a sentence, under the pop-up that picked it.
    @MainActor var caption: String {
        switch self {
        case let .press(.keyCombination(combination)):
            if OfferedActions.offer(binding: self) != nil {
                return String(localized: "Presses \(combination.symbols).", comment: "Under the action's pop-up, in a gesture's sheet and on onboarding's first-gesture step, while it is a preset such as Copy. The value is the preset's key combination as symbols, such as ⌘C.")
            }
            return String(localized: "Presses these keys. To change them, click the keys and press new ones.", comment: "Under the form in a gesture's sheet bound to a key combination the person recorded.")
        case let .press(.modifier(key)):
            return String(localized: "Presses \(key.name) on its own, then lets go.", comment: "Under the form in a gesture's sheet bound to a modifier key alone. The value is the key's name, such as Right Option.")
        case let .press(.mediaKey(key)):
            return String(localized: "Presses the \(key.name) key.", comment: "Under the action's pop-up, in a gesture's sheet and on onboarding's first-gesture step, while it is a media key. The value is the key's name, such as Play / Pause.")
        case .press(.middleButton):
            return String(localized: "Opens a link in a new tab, as a mouse's middle button does.", comment: "Under the action's pop-up, in a gesture's sheet and on onboarding's first-gesture step, while it is Middle Click: what a middle click is for, said for somebody who never had a mouse's middle button.")
        case .launch(.app):
            return String(localized: "Opens the app, or brings it to the front if it’s already open.", comment: "Under the form in a gesture's sheet bound to opening an application.")
        case .launch(.webAddress):
            return String(localized: "Opens the URL in the app that handles it, usually your browser.", comment: "Under the form in a gesture's sheet bound to opening a URL. Any address some app can open is accepted, not only web pages.")
        case .launch(.shortcut):
            return String(localized: "Runs the shortcut from your Shortcuts library.", comment: "Under the form in a gesture's sheet bound to one of the person's own Shortcuts.")
        }
    }
}
