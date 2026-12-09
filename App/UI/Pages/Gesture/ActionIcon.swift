import AppKit

/// What stands before an action's name: an app's icon, a symbol, or a warning. Shared by every
/// place an action is drawn, so its face, size and gap are stated once.
enum ActionIcon: Equatable {
    case file(URL)
    case symbol(String)
    case warning

    /// Matches the text beside it, as a menu sizes its items' images.
    static let size: CGFloat = 16

    /// The gap between a face and the name, on either side.
    static let faceGap: CGFloat = 6

    init?(of action: Action) {
        switch action {
        case let .launch(.app(url)): self = .file(url)
        case .press(.mediaKey(.volumeUp)): self = .symbol("speaker.wave.3")
        case .press(.mediaKey(.volumeDown)): self = .symbol("speaker.wave.1")
        case .press(.mediaKey(.mute)): self = .symbol("speaker.slash")
        case .press, .launch(.webAddress), .launch(.shortcut):
            self.init(of: action.kind)
        }
    }

    /// The face every action of a kind shares; apps and keys have none.
    init?(of kind: Action.Kind) {
        switch kind {
        case .runShortcut:
            guard let shortcuts = NSWorkspace.shared.urlForApplication(
                withBundleIdentifier: "com.apple.shortcuts") else { return nil }
            self = .file(shortcuts)
        case .openURL: self = .symbol("globe")
        case .middleClick: self = .symbol("computermouse")
        case .keyCombination, .modifier, .mediaKey, .openApp: return nil
        }
    }

    @MainActor func image(size: CGFloat, ink: NSColor) -> NSImage? {
        let square = NSSize(width: size, height: size)
        switch self {
        // Drawn into a new image, never resized in place: the Finder's icon is shared and holds
        // many sizes.
        case let .file(url):
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            return NSImage(size: square, flipped: false) { rect in
                icon.draw(in: rect)
                return true
            }
        case let .symbol(name):
            return Self.centred(symbol: name, in: square,
                                colours: .init(paletteColors: [ink]), pointSize: size * 0.8)
        case .warning:
            return Self.centred(symbol: "exclamationmark.triangle.fill", in: square,
                                colours: .preferringMulticolor(), pointSize: size * 0.8)
        }
    }

    /// As wide as the glyph, not the square, so its gap to the name matches every other icon's.
    private static func centred(symbol name: String, in square: NSSize,
                                colours: NSImage.SymbolConfiguration, pointSize: CGFloat) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular).applying(colours)
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return nil }
        let drawn = symbol.size
        return NSImage(size: NSSize(width: ceil(drawn.width), height: square.height), flipped: false) { rect in
            symbol.draw(in: NSRect(x: rect.midX - drawn.width / 2, y: rect.midY - drawn.height / 2,
                                   width: drawn.width, height: drawn.height))
            return true
        }
    }
}
