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
