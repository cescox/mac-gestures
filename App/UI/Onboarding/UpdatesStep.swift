import SwiftUI

/// The step asking whether the app may update itself, offered on, to somebody who set up a version
/// that could not. Always the last step: a first setup asks on the finish step instead.
struct UpdatesStep: View {
    let onboarding: Onboarding

    private static var title: String {
        String(
            localized: "Keep \(Bundle.main.name) up to date",
            comment: """
                Heading of onboarding's step asking whether the app may install its new versions by \
                itself. %@ is the app's name.
                """)
    }

    private static var message: String {
        String(
            localized: """
                \(Bundle.main.name) can now keep itself up to date. You can change this at any time \
                in Settings.
                """,
            comment: """
                The paragraph under "Keep %@ up to date", shown once to somebody who set the app up \
                before it could update itself, above the Update Automatically switch, which stays \
                on General in the settings window. %@ is the app's name.
                """)
    }

    var body: some View {
        StepLayout(onboarding: onboarding, title: Self.title, message: Self.message) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 128, height: 128)
                .accessibilityHidden(true)
        } content: {
            // In a box, as System Settings draws a switch.
            UpdateAutomaticallySwitch(isOn: Bindable(onboarding).updatesAutomatically)
                .toggleStyle(.switch)
                .padding(12)
                .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } buttons: {
            Button(Self.done) { onboarding.next() }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
    }

    private static let done = String(
        localized: "Done",
        comment: """
            Default button on onboarding's step about updates, always its last: keeps the switch as \
            set and closes the window.
            """)
}
