import SwiftUI

/// Onboarding's last step: what works now and what does not, where the app lives once the window
/// closes, whether it opens at login, and the way into the window. It says what does not work as
/// plainly as what does. A menu bar app has no Dock icon, so closing the window could read as the
/// app having quit.
struct FinishStep: View {
    let onboarding: Onboarding

    @Environment(Selection.self) private var selection

    /// The heading, which is also what VoiceOver calls the sheet while this step shows.
    static func heading(_ ending: Onboarding.Ending) -> String {
        guard ending == .permissionMissing else {
            return String(
                localized: "\(Bundle.main.name) is ready",
                comment: "Heading of onboarding's last step while %@ can see the trackpad. %@ is the app's name.")
        }
        return String(
            localized: "One thing left",
            comment: """
                Heading of onboarding's last step while macOS has not yet allowed the app to see the \
                trackpad, so no gesture works yet.
                """)
    }

    var body: some View {
        let ending = onboarding.ending
        StepLayout(heading: Self.heading(ending), text: Self.text(ending)) {
            if ending == .middleClickWithheld {
                Text(Self.withheld)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            menuBar(ending)
                .padding(.top, 20)
            openAtLogin
                .padding(.top, 12)
        } buttons: {
            Button(Self.chooseGestures) { selection.page = .gesture(fingers: onboarding.finish()) }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func menuBar(_ ending: Onboarding.Ending) -> some View {
        HStack(spacing: 12) {
            // The icon as the menu bar draws it, badge included, so the person looks for what is
            // there.
            Image(nsImage: StatusIcon.image(for: ending == .permissionMissing ? .permissionMissing : .watching))
                .frame(width: 32, height: 24)
                .background(.quinary, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.staysInTheMenuBar)
                Text(Self.comeBack)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The step's one setting, in a box as System Settings draws a switch. Off on a first launch.
    private var openAtLogin: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(OpenAtLoginSwitch.title)
                Text(Self.openAtLoginReason)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            OpenAtLoginSwitch()
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .padding(12)
        .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Words

    private static func text(_ ending: Onboarding.Ending) -> String {
        switch ending {
        case .readyWithMiddleClick(fingers: 3):
            String(
                localized: """
                    A three-finger tap now middle-clicks. You set up the rest in \(Bundle.main.name)'s window.
                    """,
                comment: """
                    The paragraph under "%@ is ready" once onboarding has set a three-finger \
                    tap to middle-click. "%@'s window" is its settings window, the one the \
                    sheet sits on. %@ is the app's name.
                    """)
        case .readyWithMiddleClick:
            String(
                localized: """
                    A four-finger tap now middle-clicks. You set up the rest in \(Bundle.main.name)'s window.
                    """,
                comment: """
                    The paragraph under "%@ is ready" once onboarding has set a four-finger tap \
                    to middle-click. "%@'s window" is its settings window, the one the sheet \
                    sits on. %@ is the app's name.
                    """)
        case .readyWithGesturesChosen:
            String(
                localized: "Your gestures do what you chose for them.",
                comment: """
                    The paragraph under "%@ is ready" on a Mac whose gestures were chosen before \
                    onboarding was ever finished.
                    """)
        case .readyWithNothingRunning, .middleClickWithheld:
            String(
                localized: """
                    Your taps and swipes don't do anything yet. You set them up in \(Bundle.main.name)'s window.
                    """,
                comment: """
                    The paragraph under "%@ is ready" when no gesture does anything yet: nothing \
                    is bound, or macOS or the Multiple taps switch has every gesture that is. \
                    "%@'s window" is its settings window, the one the sheet sits on, where \
                    gestures are set up. %@ is the app's name.
                    """)
        case .permissionMissing:
            String(
                localized: """
                    Your gestures work once \(Bundle.main.name) can see your trackpad. The banner in \(Bundle.main.name)'s \
                    window takes you there.
                    """,
                comment: """
                    The paragraph under "One thing left", at the end of onboarding while macOS has \
                    not allowed the app to see the trackpad. The banner is the one at the top of \
                    the app's settings window, which offers the permission. %@ is the app's name.
                    """)
        }
    }

    private static let withheld = String(
        localized: "Middle click works once Look up is off three fingers.",
        comment: """
            A second paragraph at the end of onboarding, when middle click is on a three-finger \
            tap and macOS's Look up has since taken that tap. "Look up" is named as System \
            Settings › Trackpad names the option.
            """)

    private static let staysInTheMenuBar = String(
        localized: "\(Bundle.main.name) stays in the menu bar",
        comment: """
            At the end of onboarding, beside a picture of the app's menu bar icon: the app has no Dock \
            icon and keeps running when its window closes. %@ is the app's name.
            """)

    private static let comeBack = String(
        localized: "Click it there, or open \(Bundle.main.name) again, to come back here.",
        comment: """
            Under "%@ stays in the menu bar" at the end of onboarding; "it" is the menu bar \
            icon. Opening the app again is the second way because macOS can hide menu bar icons. %@ is the app's name.
            """)

    private static let openAtLoginReason = String(
        localized: "So your gestures keep working after a restart.",
        comment: """
            Under the Open at Login switch at the end of onboarding: why somebody would want it.
            """)

    private static let chooseGestures = String(
        localized: "Choose Gestures",
        comment: """
            Default button at the end of onboarding: closes the sheet onto the gesture page where \
            the person chooses what their gestures do.
            """)
}
