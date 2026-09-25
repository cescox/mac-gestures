import SwiftUI

/// The shape every step of onboarding fills: a title, the message under it, whatever the step adds,
/// and its buttons at the trailing edge. Every step has a way out among its buttons: a sheet
/// disables the window's close button and ⌘W.
struct StepLayout<Content: View, Buttons: View>: View {
    let heading: String
    let text: String
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(heading)
                .font(.title2)
                .fontWeight(.semibold)
            Text(text)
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

/// Numbered steps in a box, each number in a tinted circle. Attributed strings, so the words of
/// a button or list item they name can be bold, as the screen shows them.
struct NumberedSteps: View {
    let steps: [AttributedString]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(index + 1, format: .number)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(.tint, in: Circle())
                    Text(step)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
