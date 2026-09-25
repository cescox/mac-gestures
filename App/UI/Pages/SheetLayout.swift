import SwiftUI

/// The shape every sheet a page opens fills: a header, the content, a rule, and buttons along the
/// bottom. The content brings its own insets. Width is stated, since a sheet is given no space to
/// adapt to; height is whatever the content comes to.
struct SheetLayout<Content: View, Buttons: View>: View {
    let title: String
    let width: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        // Zero: every piece brings its own gap, and a stack spacing would add to all of them.
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.headline)
                .scenePadding([.horizontal, .top])

            content

            // Nothing above the rule: the content's own inset is already the gap this wants.
            Divider()
            HStack { buttons }
                .scenePadding(.horizontal)
                .padding(.vertical)
        }
        .frame(width: width)
    }
}
