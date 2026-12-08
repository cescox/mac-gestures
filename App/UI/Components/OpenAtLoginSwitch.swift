import SwiftUI

/// The switch that starts the app at login, on General and at the end of onboarding.
///
/// It shows what the system says, never what was last asked: Login Items can change it while the
/// app is not running, and a registration can fail.
///
/// Named as System Settings names its own list of these.
struct OpenAtLoginSwitch: View {
    @State private var isRegistered = LoginItem.isRegistered

    var body: some View {
        Toggle(
            isOn: Binding(
                get: { isRegistered },
                // `LoginItem` answers with the state the system reached, not the one asked for.
                set: { isRegistered = LoginItem.setRegistered($0) })
        ) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.title)
                // Part of the switch's label, never laid out beside it: a hidden label is still
                // read by VoiceOver and fails the accessibility audit.
                Text(Self.why)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Out to the far edge, so the switch sits at the trailing end of its row.
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppearOrActivate { isRegistered = LoginItem.isRegistered }
    }

    private static let title = String(
        localized: "Open at Login",
        comment: """
            The switch that starts the app when you log in, on General and at the end of onboarding. \
            Must match System Settings › General › Login Items & Extensions in this language, \
            which heads its list the same way.
            """)

    private static let why = String(
        localized: "So your gestures keep working after a restart.",
        comment: "Under the Open at Login switch, on General and at the end of onboarding: why somebody would want it.")
}
