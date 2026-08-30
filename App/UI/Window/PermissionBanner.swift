import SwiftUI
import Recognition
import Trackpads

/// The strip across every page while Input Monitoring is denied, with the button that fixes it.
/// On every page: a tap made without it still works in the app's own window, hiding the denial
/// there.
/// Tinted so it does not read as one more section of a grouped form.
struct PermissionBanner: View {
    let denial: InputMonitoring.Denial
    /// Handed on to `InputMonitoring.allow`, which is the only thing the button does with it.
    let listening: Listening

    /// How much of the system yellow the ground takes.
    private static let tint = 0.15

    /// Half the system's own padding, which makes this a strip rather than a card.
    private static let vertical: CGFloat = 8

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .font(.title3)
                // Decoration: the words carry the same news.
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(denial.words)
                // Only while the switch is on, the only time it is true: an app switched off sees
                // no taps anywhere.
                // Smaller but not dimmer: the secondary colour on the tinted ground falls below the
                // contrast this size is held to.
                if let detail = denial.detail, listening.isOn {
                    Text(detail).font(.caption)
                }
            }
            Spacer()
            Button(InputMonitoring.remedy) { InputMonitoring.allow(listening) }
        }
        // Horizontal is the system's own, so words begin where padded content elsewhere does.
        .padding(.horizontal)
        .padding(.vertical, Self.vertical)
        // Stops at the titlebar: a background reaches into the safe area, which under a full-size
        // content view is the titlebar, and would tint the window's title.
        .background(Color.yellow.opacity(Self.tint), ignoresSafeAreaEdges: [])
    }
}
