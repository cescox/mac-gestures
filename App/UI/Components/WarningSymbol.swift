import SwiftUI

/// The yellow triangle for news that a page cannot do what it offers right now. Decoration, always:
/// the words beside it carry the news, and announcing the symbol too would open each with a
/// triangle. The size is the caller's, through the font.
struct WarningSymbol: View {
    /// How much of the same yellow a ground behind the words takes.
    static let tint = 0.15

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(.yellow)
            .accessibilityHidden(true)
    }
}
