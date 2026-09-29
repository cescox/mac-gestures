import AppKit
import SwiftUI

/// An action as a gesture row shows it: a face (keycap, icon or warning) and a name where one
/// exists. An app or Shortcut no longer there wears a warning, keeping its name.
struct ActionLabel: View {
    let action: Action

    @Environment(\.shortcuts) private var shortcuts

    var body: some View {
        // Name on the baseline so the row can align it; icon and keycap centred on the capitals.
        HStack(alignment: .firstTextBaseline, spacing: Self.faceGap) {
            if Self.isMissing(action, shortcuts: shortcuts) {
                Self.warning
                    .centredOnCapitals()
            } else if let icon = Self.icon(of: action) {
                Self.image(icon)
                    .centredOnCapitals()
            }
            if let name = Self.name(of: action) {
                // Cut by `shortened`, not by `Text`: a wider frame would centre a cut name and
                // leave a gap.
                Text(Self.shortened(name, toFit: Self.nameWidth))
                    .lineLimit(1)
                    .fixedSize()
            }
            if let keycap = Self.keycap(of: action) {
                Keycap(keys: keycap)
                    .centredOnCapitals()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(action, shortcuts: shortcuts))
    }

    /// Whether the thing an action opens or runs is no longer there. Known, never guessed:
    /// `shortcuts` is nil while the library is being read or could not be, and no Shortcut is
    /// called missing then.
    static func isMissing(_ action: Action, shortcuts: [String]?) -> Bool {
        switch action {
        case let .openApp(url): !FileManager.default.fileExists(atPath: url.path)
        case let .runShortcut(name): shortcuts.map { !$0.contains(name) } ?? false
        default: false
        }
    }

    /// The face of an action that cannot run, drawn by `Icon.warning` so it is one picture
    /// everywhere.
    @MainActor static var warning: some View {
        Image(nsImage: Icon.warning.image(size: iconSize, ink: .labelColor) ?? NSImage())
    }

    /// The gap between a face and the name, one value for every place an action is drawn: the row,
    /// the closed pop-up's title and the App button.
    static let faceGap: CGFloat = 6

    enum Icon: Equatable {
        case file(URL)
        case symbol(String)
        case warning

        /// The icon for AppKit to draw, in a square of `size`, so a title measures the same
        /// whichever it leads. A symbol is drawn in `ink`: nothing in a drawn title tints it.
        @MainActor func image(size: CGFloat, ink: NSColor) -> NSImage? {
            let square = NSSize(width: size, height: size)
            switch self {
            // Drawn into an image of its own: the Finder's icon comes back shared and holding many
            // sizes, and one resized in place was drawn at another.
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

        /// A symbol drawn centred in an image as wide as the glyph, so its gap to the name matches
        /// any other icon's: in a full square a narrow glyph carried a margin each side.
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

    static func icon(of action: Action) -> Icon? {
        switch action {
        case let .openApp(url): .file(url)
        case .mediaKey(.mute): .symbol("speaker.slash")
        default: icon(of: action.kind)
        }
    }

    /// The face every action of a kind shares; apps and keys have none.
    static func icon(of kind: Action.Kind) -> Icon? {
        switch kind {
        case .runShortcut:
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts").map(Icon.file)
        case .openURL: .symbol("globe")
        case .middleClick: .symbol("computermouse")
        case .keyCombination, .modifier, .mediaKey, .openApp: nil
        }
    }

    /// Nil where the keycap is the whole face.
    static func name(of action: Action) -> String? {
        if case .keyCombination = action {
            guard let offer = OfferedActions.offer(for: action), offer.action == action else { return nil }
            return offer.name
        }
        return OfferedActions.name(of: action)
    }

    static func keycap(of action: Action) -> String? {
        switch action {
        case let .keyCombination(combination): combination.symbols.isEmpty ? nil : combination.symbols
        case let .modifier(key): key.symbol
        case let .mediaKey(key): key.symbol
        default: nil
        }
    }

    /// Not for a glyph that is just the name drawn.
    static func speaksKeys(of action: Action) -> Bool {
        if case .keyCombination = action { true } else { false }
    }

    static func spoken(_ action: Action, shortcuts: [String]? = nil) -> String {
        guard !isMissing(action, shortcuts: shortcuts) else {
            let name = OfferedActions.name(of: action)
            return String(
                localized: "\(name), not found",
                comment: "What VoiceOver reads for a gesture's action when the app it opens or the Shortcut it runs is no longer there. The value is the app's or the Shortcut's name.")
        }
        guard speaksKeys(of: action), let keys = keycap(of: action) else {
            return OfferedActions.name(of: action)
        }
        return name(of: action).map { Separator.spoken($0, keys) } ?? keys
    }

    @ViewBuilder private static func image(_ icon: Icon) -> some View {
        switch icon {
        case let .file(url):
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: iconSize, height: iconSize)
        case .symbol:
            // The picture the closed pop-up draws, so the two cannot differ in size.
            Image(nsImage: icon.image(size: iconSize, ink: .black) ?? NSImage())
                .renderingMode(.template)
        case .warning:
            warning
        }
    }

    /// The side of every icon, wherever an action is drawn. Sized to the text beside it, so the
    /// same app is never two sizes on one page.
    static let iconSize: CGFloat = 16

    /// Cut in the middle, so long names differing at their end read apart.
    static func shortened(_ name: String, toFit width: CGFloat) -> String {
        let font = NSFont.preferredFont(forTextStyle: .body)
        func fits(_ text: String) -> Bool { (text as NSString).size(withAttributes: [.font: font]).width <= width }
        guard !fits(name) else { return name }
        let letters = Array(name)
        for kept in stride(from: letters.count - 1, to: 0, by: -1) {
            let cut = String(letters.prefix((kept + 1) / 2)) + "…" + String(letters.suffix(kept / 2))
            if fits(cut) { return cut }
        }
        return "…"
    }

    /// Where a long name stops, an app's or a Shortcut's. Truncated in the middle, where two long
    /// names that differ at their end still read apart.
    private static let nameWidth: CGFloat = 220
}

extension View {
    /// Centres a glyph on the capitals of its line rather than the baseline.
    func centredOnCapitals() -> some View {
        alignmentGuide(.firstTextBaseline) { $0.height / 2 + capitalsHalfHeight }
    }
}

let capitalsHalfHeight = NSFont.preferredFont(forTextStyle: .body).capHeight / 2

extension ActionPicker.Entry {
    @MainActor init(id: String, name: String, showing action: Action) {
        self.init(id: id, name: name, keycap: ActionLabel.keycap(of: action))
        icon = ActionLabel.icon(of: action)
        speaksKeycap = ActionLabel.speaksKeys(of: action)
    }
}
