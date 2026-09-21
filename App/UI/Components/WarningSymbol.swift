import SwiftUI

/// The yellow triangle beside the permission banner. Decoration, always: the words beside it carry
/// the news, and announcing the symbol too would open it with a triangle. The size is the caller's.
struct WarningSymbol: View {
    /// How much of the same yellow the banner's strip takes behind the words.
    static let tint = 0.15

    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(.yellow)
            .accessibilityHidden(true)
    }
}
