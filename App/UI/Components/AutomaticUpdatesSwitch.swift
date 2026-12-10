import SwiftUI

/// The switch that lets the app install new versions by itself, on General and in onboarding.
/// Bound by whoever shows it: General writes it straight away, onboarding once it finishes.
struct AutomaticUpdatesSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            // Laid out as Open at Login's: the why is part of the label, never beside it.
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.title)
                Text(Self.why)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private static let title = String(
        localized: "Automatic Updates",
        comment: """
            The switch that lets the app install its new versions by itself, on General and in \
            onboarding. Named as macOS names its own, in Software Update.
            """)

    private static let why = String(
        localized: "New versions install while you're away from your Mac.",
        comment: "Under the Automatic Updates switch, on General and in onboarding: when an update installs.")
}
