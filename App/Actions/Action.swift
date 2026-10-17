import Foundation

/// What a gesture does when it fires: a key or a button pressed, or something launched.
///
/// A preset like *Copy* is not a case: picking it stores a key combination, so the preset library
/// can change without anything stored going stale.
enum Action: Hashable, Sendable {
    /// A key or a button, pressed and released.
    case press(KeyOrButton)
    /// An app, a web address or a Shortcut, launched.
    case launch(Launch)

    /// What an action launches.
    enum Launch: Hashable, Sendable {
        /// An application, by where it sits on disk.
        case app(URL)
        /// A web address, in whatever the person has set as their browser.
        case webAddress(URL)
        /// One of the person's own Shortcuts, by the name their library gives it.
        case shortcut(name: String)

        /// Whether an app is still at the address it was bound by.
        static func appExists(at url: URL) -> Bool {
            FileManager.default.fileExists(atPath: url.path)
        }
    }

    /// Which kind of action it is, without what it holds. The raw values are the stored format:
    /// renaming a case without keeping its raw value orphans everything bound as that kind.
    enum Kind: String, CaseIterable, Hashable, Sendable {
        case keyCombination, modifier, mediaKey, middleClick, runShortcut, openApp, openURL
    }

    /// The middle button, pressed and released.
    static let middleClick = Action.press(.middleButton)

    var kind: Kind {
        switch self {
        case .press(.keyCombination): .keyCombination
        case .press(.modifier): .modifier
        case .press(.mediaKey): .mediaKey
        case .press(.middleButton): .middleClick
        case .launch(.shortcut): .runShortcut
        case .launch(.app): .openApp
        case .launch(.webAddress): .openURL
        }
    }

    /// Whether what it opens or runs is gone. `shortcuts` is nil while the library is unread, and a
    /// Shortcut is not called missing then.
    func isMissing(shortcuts: [String]?) -> Bool {
        switch self {
        case let .launch(.app(url)): !Launch.appExists(at: url)
        case let .launch(.shortcut(name)): shortcuts.map { !$0.contains(name) } ?? false
        case .press, .launch(.webAddress): false
        }
    }
}
