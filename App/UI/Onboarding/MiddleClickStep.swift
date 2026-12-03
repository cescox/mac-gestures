import Recognition
import SwiftUI

/// Onboarding's first gesture: middle click offered as a suggestion, then tried on the live pad in
/// the same step. Four fingers while Look up owns three, since a tap macOS takes would be an offer
/// that does nothing. Without the permission it is added but cannot be tried, and says so.
struct MiddleClickStep: View {
    let onboarding: Onboarding

    @Environment(GestureHistory.self) private var history
    @State private var hasTriedIt = false

    private var isTrying: Bool {
        onboarding.isMiddleClickAdded && onboarding.isAllowed
    }

    private var tap: Recognition.Gesture {
        .tap(fingers: onboarding.middleClickFingers, count: 1)
    }

    private static func title(_ onboarding: Onboarding) -> String {
        guard onboarding.isMiddleClickAdded else {
            return String(
                localized: "Your first gesture",
                comment: """
                    Heading of onboarding's step suggesting a first gesture, on the app's first \
                    launch. The paragraph under it suggests middle click.
                    """)
        }
        guard onboarding.isAllowed else {
            return String(
                localized: "Middle click is set",
                comment: """
                    Heading of onboarding's middle-click step once middle click is added while \
                    macOS has not yet allowed the app to see the trackpad, so it cannot be tried.
                    """)
        }
        return String(
            localized: "Try it now",
            comment: """
                Heading of onboarding's middle-click step once middle click is added: the person \
                taps to try it, and the pad shows their fingers.
                """)
    }

    var body: some View {
        StepLayout(onboarding: onboarding, title: Self.title(onboarding), message: message) {
            VStack(spacing: 14) {
                pad.scaled(from: .demonstration, to: Pad.Glass(width: 260))
                Text(Separator.drawn(tap.name, then: Action.middleClick.name))
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.background.opacity(0.7), in: Capsule())
                    // Live, it answers the person's own tap rather than announcing one.
                    .opacity(!isTrying || hasTriedIt ? 1 : 0)
                    .accessibilityLabel(Separator.spoken(
                        Separator.spoken(Gesture.title(fingers: tap.fingers), tap.shortName),
                        then: Action.middleClick.name))
            }
        } content: {
            if isTrying && hasTriedIt {
                Label(Self.tried, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        } buttons: {
            if !onboarding.isMiddleClickAdded {
                Button(Self.notNow) { onboarding.next() }
                Button(Self.addMiddleClick) { onboarding.addMiddleClick() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            } else if hasTriedIt || !isTrying {
                Button(Self.continueTitle) { onboarding.next() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            } else {
                // The same way on, not yet the default: the step is waiting for the person's tap.
                Button(Self.continueTitle) { onboarding.next() }
            }
        }
        .onGestureEvents(from: history) { events in
            guard isTrying, events.contains(where: { $0.fired == tap }) else { return }
            hasTriedIt = true
        }
    }

    @ViewBuilder private var pad: some View {
        if isTrying {
            LivePad(palmGuard: nil, glass: .demonstration)
        } else {
            // Added but unable to run: still, so it never looks as if it works.
            DemoPad(
                fingers: tap.fingers, performing: onboarding.isMiddleClickAdded ? nil : tap,
                isPaused: onboarding.isMiddleClickAdded)
                .opacity(onboarding.isMiddleClickAdded ? 0.5 : 1)
        }
    }

    private var message: String {
        guard onboarding.isMiddleClickAdded else {
            guard onboarding.middleClickFingers == 4 else {
                return String(
                    localized: """
                        We suggest a middle click: tap with three fingers to open a link in a new \
                        tab. You can make any gesture do anything later.
                        """,
                    comment: """
                        The paragraph under "Your first gesture" on onboarding: suggests middle \
                        click, says what it does so the person knows what they are agreeing to, \
                        and that it is one choice among many.
                        """)
            }
            return String(
                localized: """
                    We suggest a middle click: tap with four fingers to open a link in a new tab, \
                    since three fingers open Look up on this Mac. You can make any gesture do \
                    anything later.
                    """,
                comment: """
                    The paragraph under "Your first gesture" on onboarding, on a Mac where macOS's \
                    Look up has the three-finger tap, so the suggestion is a four-finger tap. \
                    "Look up" is named as System Settings › Trackpad names the option.
                    """)
        }
        guard onboarding.isAllowed else {
            return String(
                localized: "It starts working as soon as \(Bundle.main.name) can see your trackpad.",
                comment: """
                    The paragraph under "Middle click is set" on onboarding, while macOS has not \
                    yet allowed the app to see the trackpad. %@ is the app's name.
                    """)
        }
        guard onboarding.middleClickFingers == 4 else {
            return String(
                localized: "Tap anywhere on your trackpad with three fingers.",
                comment: "The paragraph under \"Try it now\" on onboarding, once middle click is on a three-finger tap.")
        }
        return String(
            localized: "Tap anywhere on your trackpad with four fingers.",
            comment: "The paragraph under \"Try it now\" on onboarding, once middle click is on a four-finger tap.")
    }

    private static let tried = String(
        localized: "That's a middle click.",
        comment: """
            Under "Try it now" on onboarding, once the person's own tap has middle-clicked.
            """)

    private static let notNow = String(
        localized: "Not Now",
        comment: "Button on onboarding's middle-click step that moves on without adding middle click.")

    private static let addMiddleClick = String(
        localized: "Add Middle Click",
        comment: """
            Default button on onboarding's middle-click step: sets the suggested tap — three \
            fingers, or four — to middle-click, and stays for the person to try it.
            """)

    private static let continueTitle = String(
        localized: "Continue",
        comment: """
            Button on onboarding's middle-click step once middle click is added: moves on, and \
            middle click stays added. The default button once the person's tap has worked, or \
            when it cannot yet be tried.
            """)
}
