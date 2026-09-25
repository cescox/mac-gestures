import SwiftUI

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
