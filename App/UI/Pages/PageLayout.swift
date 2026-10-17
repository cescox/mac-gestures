import SwiftUI

/// A page: what is pinned at the top, and the content that scrolls under it. The page owns the one
/// scroller; what is pinned is its top inset, not a view above it, or the titlebar draws a rule
/// across the pane. Every distance is the scene padding.
struct PageLayout<Pinned: View, Content: View>: View {
    private let pinned: Pinned?
    private let content: Content

    init(@ViewBuilder pinned: () -> Pinned, @ViewBuilder content: () -> Content) {
        self.pinned = pinned()
        self.content = content()
    }

    var body: some View {
        if let pinned {
            scroller
                .safeAreaInset(edge: .top, spacing: 0) {
                    pinned
                        .frame(maxWidth: .infinity)
                        .scenePadding(.bottom)
                        .background(.background)
                }
        } else {
            scroller
        }
    }

    private var scroller: some View {
        ScrollView {
            content.scenePadding(.bottom)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

extension PageLayout where Pinned == EmptyView {
    init(@ViewBuilder content: () -> Content) {
        self.pinned = nil
        self.content = content()
    }
}

extension Form {
    /// This form as a box: the grouped drawing without the scroller and inset the page provides. A
    /// sheet's form is `fitted()` instead.
    @MainActor func boxed() -> some View {
        formStyle(.grouped)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, -Self.inset)
    }

    /// What a grouped form puts above and below its box. Nothing supported turns it off, so it is
    /// taken back here.
    private static var inset: CGFloat { 20 }
}
