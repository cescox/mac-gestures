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
            Self.title,
            isOn: Binding(
                get: { isRegistered },
                // `LoginItem` answers with the state the system reached, not the one asked for.
                set: { isRegistered = LoginItem.setRegistered($0) }))
            .onAppearOrActivate { isRegistered = LoginItem.isRegistered }
    }

    /// Not `private`: where the label is laid out apart, it says the same.
    static let title = String(
        localized: "Open at Login",
        comment: """
            The switch that starts the app when you log in, on General and at the end of onboarding. \
            Must match System Settings › General › Login Items & Extensions in this language, \
            which heads its list the same way.
            """)
}
