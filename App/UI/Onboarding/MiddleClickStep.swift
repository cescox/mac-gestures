import SwiftUI

/// Onboarding's offer of a middle click: one tap of three fingers, one yes away. Four fingers
/// while Look up owns three, since a tap macOS takes would be an offer that does nothing; the way
/// to free three fingers is folded beneath it so the offer does not become instructions.
struct MiddleClickStep: View {
    let onboarding: Onboarding

    @State private var showsLookUpSteps = false

    /// The heading, which is also what VoiceOver calls the sheet while this step shows.
    static func heading(fingers: Int) -> String {
        guard fingers == 4 else {
            return String(
                localized: "Start with a middle click",
                comment: """
                    Heading of onboarding's step offering to set a three-finger tap to \
                    middle-click, on the app's first launch.
                    """)
        }
        return String(
            localized: "Middle click on four fingers",
            comment: """
                Heading of onboarding's step offering middle click, on a Mac where macOS's Look up \
                has the three-finger tap, so the offer is a four-finger tap instead.
                """)
    }

    var body: some View {
        let fingers = onboarding.middleClickFingers
        StepLayout(heading: Self.heading(fingers: fingers), text: Self.text(fingers: fingers)) {
            if fingers == 4 {
                freeThreeFingers
                    .padding(.top, 12)
            }
        } buttons: {
            Button(Self.skip) { onboarding.skip() }
            Button(Self.addMiddleClick) { onboarding.addMiddleClick() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    /// The fold, and under it the Three Fingers page's own two steps and button for Look up.
    private var freeThreeFingers: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(showsLookUpSteps ? Self.hideSteps : Self.useThreeFingers) {
                showsLookUpSteps.toggle()
            }
            .buttonStyle(.link)
            if showsLookUpSteps {
                NumberedSteps(steps: Self.lookUpSteps)
                OpenTrackpadSettingsButton()
            }
        }
    }

    private static var lookUpSteps: [AttributedString] {
        SystemGestureCopy(option: .lookUp, fingers: 3, partner: nil, bound: nil).steps
    }

    private static func text(fingers: Int) -> String {
        guard fingers == 4 else {
            return String(
                localized: "Tap with three fingers to middle-click: open a link in a new tab, or close a tab.",
                comment: """
                    The paragraph under "Start with a middle click" on onboarding: what a middle \
                    click does, so the person knows what they are agreeing to.
                    """)
        }
        return String(
            localized: """
                On this Mac, a three-finger tap opens Look up. Tap with four fingers to \
                middle-click instead, and keep Look up.
                """,
            comment: """
                The paragraph under "Middle click on four fingers" on onboarding, on a Mac where \
                macOS's Look up has the three-finger tap. "Look up" is named as System Settings › \
                Trackpad names the option.
                """)
    }

    private static let useThreeFingers = String(
        localized: "Use three fingers instead…",
        comment: """
            Link on onboarding's four-finger middle-click offer that unfolds the steps for freeing \
            the three-finger tap from macOS's Look up.
            """)

    private static let hideSteps = String(
        localized: "Hide these steps",
        comment: """
            The same link once the steps for freeing the three-finger tap are showing: folds them \
            away again.
            """)

    private static let skip = String(
        localized: "Skip",
        comment: "Button on onboarding's middle-click step that moves on without binding anything.")

    private static let addMiddleClick = String(
        localized: "Add Middle Click",
        comment: """
            Default button on onboarding's middle-click step: sets the offered tap — three \
            fingers, or four — to middle-click, and moves on.
            """)
}
