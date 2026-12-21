import SwiftUI

/// The shape every sheet a page opens fills: a header, the content, a rule, and buttons along
/// the bottom. The content brings its own insets. Width is stated, since a sheet is given no
/// space to adapt to; height is whatever the content comes to.
struct SheetLayout<Header: View, Content: View, Buttons: View>: View {
    let width: CGFloat
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        // Zero: every piece brings its own gap, and a stack spacing would add to all of them.
        VStack(alignment: .leading, spacing: 0) {
            header
                .scenePadding([.horizontal, .top])

            content

            // Nothing above the rule: the content's own inset is already the gap this wants.
            Divider()
            HStack { buttons }
                .scenePadding(.horizontal)
                .padding(.vertical)
        }
        .frame(width: width)
        // A sheet presented from a row's value inherits the form's trailing alignment for values.
        .multilineTextAlignment(.leading)
    }
}

extension Form {
    /// This form as a sheet's content: grouped, never scrolled, exactly as tall as what is in it.
    /// Sized by content, never a stated height, which would promise how long every caption is in
    /// every language.
    @MainActor func fitted() -> some View {
        formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
    }
}
