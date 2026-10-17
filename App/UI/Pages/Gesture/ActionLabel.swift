import AppKit
import SwiftUI

/// An action as a gesture row shows it: a face (keycap, icon or warning) and a name where one
/// exists. An app or Shortcut no longer there wears a warning, keeping its name.
struct ActionLabel: View {
    let action: Action

    @Environment(\.shortcuts) private var shortcuts

    var body: some View {
        // Name on the baseline so the row can align it; icon and keycap centred on the capitals.
        HStack(alignment: .firstTextBaseline, spacing: ActionIcon.faceGap) {
            if action.isMissing(shortcuts: shortcuts) {
                Self.warning
                    .centredOnCapitals()
            } else if let icon = ActionIcon(of: action) {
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

    @MainActor static var warning: some View {
        Image(
            nsImage: ActionIcon.warning.image(size: ActionIcon.size, ink: .labelColor) ?? NSImage())
    }

    /// Nil where the keycap is the whole face.
    static func name(of action: Action) -> String? {
        switch action {
        case .press(.keyCombination): OfferedActions.offer(binding: action)?.name
        case .press(.modifier), .press(.mediaKey), .press(.middleButton), .launch: action.name
        }
    }

    static func keycap(of action: Action) -> String? {
        switch action {
        case let .press(.keyCombination(combination)):
            combination.symbols.isEmpty ? nil : combination.symbols
        case let .press(.modifier(key)): key.symbol
        case let .press(.mediaKey(key)): key.symbol
        case .press(.middleButton), .launch: nil
        }
    }

    /// Not for a glyph that is just the name drawn.
    static func speaksKeys(of action: Action) -> Bool {
        switch action {
        case .press(.keyCombination): true
        case .press(.modifier), .press(.mediaKey), .press(.middleButton), .launch: false
        }
    }

    static func spoken(_ action: Action, shortcuts: [String]? = nil) -> String {
        guard !action.isMissing(shortcuts: shortcuts) else {
            let name = action.name
            return String(
                localized: "\(name), not found",
                comment: "What VoiceOver reads for a gesture's action when the app it opens or the Shortcut it runs is no longer there. The value is the app's or the Shortcut's name.")
        }
        guard speaksKeys(of: action), let keys = keycap(of: action) else {
            return action.name
        }
        return name(of: action).map { Separator.spoken($0, keys) } ?? keys
    }

    @ViewBuilder private static func image(_ icon: ActionIcon) -> some View {
        switch icon {
        case let .file(url):
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: ActionIcon.size, height: ActionIcon.size)
        case .symbol:
            // The picture the closed pop-up draws, so the two cannot differ in size.
            Image(nsImage: icon.image(size: ActionIcon.size, ink: .black) ?? NSImage())
                .renderingMode(.template)
        case .warning:
            warning
        }
    }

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

    private static let nameWidth: CGFloat = 220
}
