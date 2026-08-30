import SwiftUI
import Recognition
import Trackpads

/// The ask for Input Monitoring at full size: what the app is, the one permission it cannot work
/// without, and the button.
/// A sheet, so it blocks what is behind it without disabling anything. Dismissing it hands the job
/// to the banner.
struct PermissionSheet: View {
    let listening: Listening
    /// Told when the person puts this away themselves, so nothing raises it again this run.
    let dismiss: @MainActor () -> Void

    /// Wide enough that the paragraph breaks into a few lines rather than one long one.
    private static let width: CGFloat = 420

    /// What VoiceOver calls the sheet. Set on the sheet's own view by `Window`: a hosting
    /// controller's view is the element VoiceOver lands on.
    static let name = String(
        localized: "\(Bundle.main.name) needs one permission",
        comment: """
            Heading of the sheet the app puts over its settings window while macOS has not allowed \
            it to watch the trackpad. The paragraph under it says which permission and why. %@ is the app's name.
            """
    )

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.tap.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
                // Decoration: the heading says what this is.
                .accessibilityHidden(true)
            Text(Self.name)
                .font(.title2)
                .fontWeight(.semibold)
            Text(
                """
                \(Bundle.main.name) turns deliberate taps on your trackpad into actions. macOS only lets an app \
                watch the trackpad once you allow Input Monitoring.
                """,
                comment: """
                    The paragraph on the sheet that asks for Input Monitoring. Input Monitoring is \
                    named exactly as System Settings names it, so it can be found there. Nothing \
                    here says what the app can still do without the permission: the answer differs \
                    by launch, and this has to be true on all of them. %@ is the app's name.
                    """
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            // The way out beside the way on, which makes this a sheet rather than a wall; Not Now
            // is the plain button.
            HStack {
                Button(Self.notNow) { dismiss() }
                Button(InputMonitoring.remedy) { InputMonitoring.allow(listening) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .frame(width: Self.width)
        .padding()
    }

    private static var notNow: String {
        String(
            localized: "Not Now",
            comment: """
                Button that puts away the sheet asking for Input Monitoring, without allowing \
                anything. Named as macOS names it in its own prompts. The bar across the window \
                goes on saying what is missing.
                """
        )
    }
}
