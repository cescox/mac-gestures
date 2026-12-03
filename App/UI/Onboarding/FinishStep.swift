import SwiftUI

/// Onboarding's last step: where the app lives once the window closes, whether it opens at login,
/// and the way into the window. While the permission is missing it says plainly that nothing works
/// yet. A menu bar app has no Dock icon, so closing the window could read as the app having quit.
struct FinishStep: View {
    let onboarding: Onboarding
    /// Opens the settings window at the gesture page of this many fingers.
    let chooseGestures: (Int) -> Void

    private static func title(_ onboarding: Onboarding) -> String {
        guard onboarding.isAllowed else {
            return String(
                localized: "One thing left",
                comment: """
                    Heading of onboarding's last step while macOS has not yet allowed the app to \
                    see the trackpad, so no gesture works yet.
                    """)
        }
        return String(
            localized: "You're all set",
            comment: "Heading of onboarding's last step while the app can see the trackpad.")
    }

    var body: some View {
        StepLayout(onboarding: onboarding, title: Self.title(onboarding), message: message) {
            MenuBarPicture(state: onboarding.isAllowed ? .watching : .permissionMissing)
        } content: {
            // In a box, as System Settings draws a switch.
            OpenAtLoginSwitch(why: Self.openAtLoginWhy)
                .toggleStyle(.switch)
                .padding(12)
                .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } buttons: {
            Button(Self.chooseGesturesTitle) { chooseGestures(onboarding.finish()) }
            Button(Self.done) { _ = onboarding.finish() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var message: String {
        guard onboarding.isAllowed else {
            return String(
                localized: """
                    Your gestures start working once \(Bundle.main.name) can see your trackpad. \
                    Its icon in the menu bar takes you there.
                    """,
                comment: """
                    The paragraph under "One thing left", at the end of onboarding while macOS has \
                    not allowed the app to see the trackpad. The icon's menu offers the \
                    permission. %@ is the app's name.
                    """)
        }
        return String(
            localized: """
                \(Bundle.main.name) lives in the menu bar, not the Dock. Click its icon to change \
                your gestures or switch \(Bundle.main.name) off.
                """,
            comment: """
                The paragraph under "You're all set" at the end of onboarding: the app has no Dock \
                icon and keeps running when its window closes. %@ is the app's name.
                """)
    }

    private static let openAtLoginWhy = String(
        localized: "So your gestures keep working after a restart.",
        comment: "Under the Open at Login switch at the end of onboarding: why somebody would want it.")

    private static let done = String(
        localized: "Done",
        comment: """
            Default button at the end of onboarding: closes its window. A line then points at the \
            app's icon in the menu bar.
            """)

    private static let chooseGesturesTitle = String(
        localized: "Choose Gestures",
        comment: """
            Button at the end of onboarding, beside Done: closes it and opens the settings window \
            on the gesture page where the person chooses what their gestures do.
            """)
}

/// A strip of menu bar with the app's real icon picked out, badge included while nothing can run,
/// so the person looks for what is there. No clock or anything else that would read as somebody
/// else's Mac.
private struct MenuBarPicture: View {
    let state: Listening.State

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "wifi")
            Image(systemName: "battery.75percent")
            Image(nsImage: StatusIcon.image(for: state))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.tint.opacity(0.25), in: RoundedRectangle(cornerRadius: 5))
            Image(systemName: "switch.2")
            Image(systemName: "magnifyingglass")
        }
        .font(.system(size: 13))
        .padding(.horizontal, 18)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        // A picture of what the paragraph says.
        .accessibilityHidden(true)
    }
}
