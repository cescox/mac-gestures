import SwiftUI

/// A page: one grouped form, with what is pinned above it. The pinned view sits in a scroller
/// that never scrolls: macOS keeps the toolbar clear over a scroller and shows its band only
/// while the pointer is on it. An empty grouped form is the ground, so the pinned block matches
/// the form's colour on any macOS. With nothing pinned the form's top margin is taken back.
struct PageLayout<Pinned: View, Sections: View>: View {
    private let pinned: Pinned?
    private let sections: Sections

    init(@ViewBuilder pinned: () -> Pinned, @ViewBuilder sections: () -> Sections) {
        self.pinned = pinned()
        self.sections = sections()
    }

    var body: some View {
        VStack(spacing: 0) {
            if let pinned {
                ScrollView {
                    pinned.frame(maxWidth: .infinity)
                }
                .scrollDisabled(true)
                .fixedSize(horizontal: false, vertical: true)
            }
            Form {
                sections
            }
            .formStyle(.grouped)
            .padding(.top, pinned == nil ? -GroupedForm.topMargin : 0)
        }
        .background {
            Form {}
                .formStyle(.grouped)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

extension PageLayout where Pinned == EmptyView {
    init(@ViewBuilder sections: () -> Sections) {
        self.pinned = nil
        self.sections = sections()
    }
}

private enum GroupedForm {
    /// What a grouped form puts above its first box; nothing supported turns it off. Read off an
    /// empty grouped form, so it is whatever the running macOS adds.
    @MainActor static let topMargin: CGFloat = measured()

    /// A function, not the property's initialiser: the hosting view there warns that the form's
    /// conformance to View may be isolated.
    @MainActor private static func measured() -> CGFloat {
        NSHostingView(
            rootView: Form {}.formStyle(.grouped).fixedSize(horizontal: false, vertical: true)
        ).fittingSize.height / 2
    }
}
