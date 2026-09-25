import SwiftUI

/// The round button that ends a row: the − that takes the action off, or the + that starts one.
/// Bordered circles as in Finder's search bar, told apart by shape rather than colour.
struct RowButton: View {
    let removing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: removing ? "minus" : "plus")
                // One frame for both glyphs: `minus` is drawn shorter than `plus`, so the buttons
                // would differ.
                .frame(width: Self.glyph, height: Self.glyph)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .help(label)
        .accessibilityLabel(label)
    }

    private var label: String { removing ? Self.removeAction : Self.addAction }

    /// One string for the +, its help tag, VoiceOver and the caption beside it: they are one
    /// control.
    static let addAction = String(
        localized: "Add Action…",
        comment: "On a gesture row nothing is bound to: the dim caption beside the +, the +'s help tag, and what VoiceOver says for it. Clicking either opens the list of actions; the trailing ellipsis says a choice follows, and belongs in every translation.")

    static let removeAction = String(
        localized: "Remove Action",
        comment: "Help tag and VoiceOver, for the − that takes the action back off a gesture row.")

    /// Just over a glyph's height: equalises the two without padding the circle past the pop-up.
    private static let glyph: CGFloat = 14

    /// Room the width of the ± with nothing drawn, so a row ending in something else lines up.
    static var footprint: some View {
        RowButton(removing: false) {}.hidden()
    }
}
