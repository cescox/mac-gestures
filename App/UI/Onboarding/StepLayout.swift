import SwiftUI

/// The shape every step of onboarding fills: a title, the message under it, whatever the step
/// adds, and its buttons at the trailing edge. Every step has a way out among its buttons: a
/// sheet disables the window's close button and ⌘W.
struct StepLayout<Content: View, Buttons: View>: View {
    let title: String
    let message: String
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            content
            HStack(spacing: 12) { buttons }
                .controlSize(.large)
                .padding(.top, 16)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}
