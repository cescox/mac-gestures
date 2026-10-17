import SwiftUI

/// Onboarding's ask for Accessibility: what it is used for and what it is not, the two things to
/// do in System Settings, and the button that opens it. Step one names macOS's own dialog before
/// it appears, quoted as the running macOS words it; macOS 27 renamed the pane and reworded
/// the dialog. Nothing confirms the grant: onboarding moves on by itself.
struct PermissionStep: View {
    let onboarding: Onboarding

    /// An introduction while onboarding is owed; on a later launch, the banner's own line.
    static func title(isOwed: Bool) -> String {
        guard isOwed else { return AccessibilityPermission.trouble }
        return String(
            localized: "Let \(Bundle.main.name) see your trackpad",
            comment: """
                Heading of the first step of onboarding, on the app's first launch, while macOS has \
                not allowed the app to watch the trackpad. The paragraph under it says what the \
                permission is for. %@ is the app's name.
                """)
    }

    var body: some View {
        StepLayout(title: Self.title(isOwed: onboarding.isOwed), message: Self.message) {
            NumberedSteps(steps: Self.steps)
                .padding(.top, 16)
            // Always laid out, shown once System Settings is open, so nothing moves when it
            // appears.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ProgressView().controlSize(.small)
                Text(Self.waitingLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
            .opacity(onboarding.isWaiting ? 1 : 0)
            .accessibilityHidden(!onboarding.isWaiting)
        } buttons: {
            Button(Self.setUpLater) { onboarding.setUpLater() }
            Button(Self.openSystemSettings) { onboarding.askForPermission() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    /// What the permission is for and what it is not. From macOS 27 the pane opens under a list of
    /// everything the access could allow, which the paragraph answers.
    private static var message: String {
        guard #available(macOS 27, *) else {
            return String(
                localized: """
                    \(Bundle.main.name) uses Accessibility to see your gestures and to click or press keys for \
                    you. It doesn't read what you type, and nothing leaves your Mac.
                    """,
                comment: """
                    The paragraph under the heading of onboarding's permission step, on macOS 14 \
                    to 26. Accessibility is named exactly as System Settings names the pane on \
                    those versions, so it can be found there. Says what the permission is used for \
                    and what it is not, before macOS shows its own warning. %@ is the app's name.
                    """)
        }
        return String(
            localized: """
                \(Bundle.main.name) uses Device Control and Data Access to see your gestures and to click or \
                press keys for you. System\u{00A0}Settings lists everything this access could \
                allow; \(Bundle.main.name) uses none of the rest, and nothing leaves your Mac.
                """,
            comment: """
                The paragraph under the heading of onboarding's permission step, on macOS 27 and \
                later. "Device Control and Data Access" must match the pane's name in System \
                Settings › Privacy & Security in this language: the SecurityPrivacyExtension's \
                string ACCESSIBILITY. The pane opens under a list of everything the access allows \
                — email, contacts, photos, the keyboard, websites, the screen — which this \
                answers. "System Settings" is joined by a non-breaking space so it never breaks; \
                keep it. %@ is the app's name.
                """)
    }

    /// The two things to do in System Settings. The bold words are what the screen shows.
    private static var steps: [AttributedString] {
        [
            dialogStep,
            AttributedString(
                localized: """
                    Switch on **\(Bundle.main.name)** in the list. macOS asks for Touch ID or your password.
                    """,
                comment: """
                    Second numbered step on onboarding's permission step: what to do in the list \
                    of apps under System Settings › Privacy & Security. The asterisks set the \
                    app's name in bold, as the list shows it. %@ is the app's name.
                    """),
        ]
    }

    private static var dialogStep: AttributedString {
        guard #available(macOS 27, *) else {
            return AttributedString(
                localized: """
                    System Settings opens. If macOS asks to let \(Bundle.main.name) “control this computer”, \
                    choose **Open\u{00A0}System\u{00A0}Settings**.
                    """,
                comment: """
                    First numbered step on onboarding's permission step, on macOS 14 to 26. \
                    "control this computer" and "Open System Settings" are quoted from macOS's own \
                    dialog: use the words your macOS shows. The button's name is joined by \
                    non-breaking spaces so it never breaks across lines; keep them. The asterisks \
                    set it in bold. %@ is the app's name.
                    """)
        }
        return AttributedString(
            localized: """
                System Settings opens. If macOS asks to let \(Bundle.main.name) “control this Mac and access \
                your data”, choose **Open\u{00A0}System\u{00A0}Settings**.
                """,
            comment: """
                First numbered step on onboarding's permission step, on macOS 27 and later. \
                "control this Mac and access your data" and "Open System Settings" are quoted from \
                macOS's own dialog: use the words your macOS shows — the universalAccessAuthWarn \
                string message.title.formatter.events. The button's name is joined by non-breaking \
                spaces so it never breaks across lines; keep them. The asterisks set it in bold. %@ is the app's name.
                """)
    }

    private static let waitingLine = String(
        localized: "Waiting for you to switch on \(Bundle.main.name)…",
        comment: """
            Shown under the steps once System Settings has been opened from onboarding, beside a \
            spinner, until the app is allowed. The app then comes back to the front by itself. %@ is the app's name.
            """)

    private static let setUpLater = String(
        localized: "Set Up Later",
        comment: """
            Button on onboarding's permission step that moves on without the permission. The \
            banner in the window and the status-bar menu go on offering it.
            """)

    private static let openSystemSettings = String(
        localized: "Open System Settings",
        comment: """
            Default button on onboarding's permission step: opens System Settings at the list \
            where the app is switched on, and macOS may then ask to let the app control the computer. \
            No ellipsis, as macOS's own dialog names the same button.
            """)
}
