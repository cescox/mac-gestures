import Recognition
import SwiftUI

/// Onboarding's first gesture: the offered tap given an action picked from the whole list, then
/// tried on the live pad. Four fingers while Look up owns three, a tap macOS takes doing nothing.
/// Once added the step names the action, with the permission or without.
struct FirstGestureStep: View {
    let onboarding: Onboarding

    @Environment(GestureHistory.self) private var history
    @State private var hasTriedIt = false
    @State private var chosen = Action.middleClick
    /// An entry that asks for more, handed to the gesture's own sheet over this window.
    @State private var asking: Asking?

    private var isTrying: Bool {
        onboarding.isFirstGestureAdded && onboarding.isAllowed
    }

    private var tap: Recognition.Gesture {
        .tap(fingers: onboarding.offeredFingers, count: 1)
    }

    /// What the headings name: the action added, or the one picked.
    private var action: Action {
        onboarding.addedAction ?? chosen
    }

    private func title() -> String {
        guard onboarding.isFirstGestureAdded else {
            return String(
                localized: "Try a gesture",
                comment: """
                    Heading of onboarding's step offering a first gesture to try, on the app's \
                    first launch. Under it the person picks what the gesture does.
                    """)
        }
        return String(
            localized: "\(action.name) is added",
            comment: """
                Heading of onboarding's first-gesture step once its action is added, whether or \
                not macOS has allowed the app yet. %@ is the action's name, such as Middle Click.
                """)
    }

    var body: some View {
        StepLayout(onboarding: onboarding, title: title(), message: message) {
            pad.scaled(from: .demonstration, to: Pad.Glass(width: 260))
        } content: {
            if !onboarding.isFirstGestureAdded {
                choice
            } else if isTrying && hasTriedIt {
                Label(Self.tried, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        } buttons: {
            if !onboarding.isFirstGestureAdded {
                Button(Self.notNow) { onboarding.next() }
                Button(Self.addAction) { onboarding.add(chosen) }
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
        // Done there binds the tap itself, and the step then says so as after Add.
        .sheet(item: $asking) { asking in
            MappingSheet(gesture: tap, saved: nil, picking: asking.offer)
        }
        .onGestureEvents(from: history) { events in
            guard isTrying, events.contains(where: { $0.fired == tap }) else { return }
            hasTriedIt = true
        }
    }

    /// The action picked, in a box as the window's sheet has it, and what it does under it.
    private var choice: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                // Said by the pop-up, which carries it as its title.
                Text(Action.title).accessibilityHidden(true)
                Spacer()
                ActionPicker(
                    groups: MappingSheet.groups(shortcuts: nil),
                    // The entry asking while its sheet is up, so cancelling shows the pick before.
                    selection: asking?.id ?? OfferedActions.offer(for: chosen)?.id ?? "",
                    picked: pick, title: Action.title)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.quinary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(chosen.caption)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
        }
    }

    @ViewBuilder private var pad: some View {
        if isTrying {
            LivePad(palmGuard: nil, glass: .demonstration)
        } else {
            // Added but unable to run: still, so it never looks as if it works.
            DemoPad(
                fingers: tap.fingers, performing: onboarding.isFirstGestureAdded ? nil : tap,
                isPaused: onboarding.isFirstGestureAdded)
                .opacity(onboarding.isFirstGestureAdded ? 0.5 : 1)
        }
    }

    private var message: String {
        guard onboarding.isFirstGestureAdded else {
            guard onboarding.offeredFingers == 4 else {
                return String(
                    localized: """
                        Start with one: tap with three fingers, and choose what it does. You can \
                        change it any time, and give other gestures their own actions.
                        """,
                    comment: """
                        The paragraph under "Try a gesture" on onboarding, above the pop-up that \
                        picks the gesture's action: says it stays changeable.
                        """)
            }
            return String(
                localized: """
                    Start with one: tap with four fingers, since three fingers open Look up on \
                    this Mac, and choose what it does. You can change it any time, and give other \
                    gestures their own actions.
                    """,
                comment: """
                    The paragraph under "Try a gesture" on onboarding, on a Mac where macOS's \
                    Look up has the three-finger tap, so the offer is a four-finger tap. "Look up" \
                    is named as System Settings › Trackpad names the option.
                    """)
        }
        guard onboarding.isAllowed else {
            return String(
                localized: "It works once you allow \(Bundle.main.name).",
                comment: """
                    The paragraph under the first-gesture step's heading once its action is added, \
                    while macOS has not yet allowed the app. %@ is the app's name.
                    """)
        }
        guard onboarding.offeredFingers == 4 else {
            return String(
                localized: "Try it: tap anywhere on your trackpad with three fingers.",
                comment: "The paragraph under \"‹action› is added\" on onboarding, with the permission, once the action is on a three-finger tap: the pad shows the person's fingers.")
        }
        return String(
            localized: "Try it: tap anywhere on your trackpad with four fingers.",
            comment: "The paragraph under \"‹action› is added\" on onboarding, with the permission, once the action is on a four-finger tap: the pad shows the person's fingers.")
    }

    /// The whole list, as the window's sheet has it. An entry that is the whole answer is picked
    /// here; one that asks for more opens that sheet, whose Done gives the tap its action.
    private func pick(_ pick: ActionPicker.Pick) {
        guard let offer = OfferedActions.offer(id: pick.id) else { return }
        if let action = offer.action {
            chosen = action
        } else {
            asking = Asking(offer: offer)
        }
    }

    private struct Asking: Identifiable {
        let offer: OfferedActions.Offer
        var id: String { offer.id }
    }

    private static let tried = String(
        localized: "It works.",
        comment: "Under the paragraph inviting the person to try their first gesture on onboarding, once their own tap is recognised.")

    private static let notNow = String(
        localized: "Not Now",
        comment: "Button on onboarding's first-gesture step that moves on without adding an action.")

    private static let addAction = String(
        localized: "Add Action",
        comment: """
            Default button on onboarding's first-gesture step: gives the offered tap — three \
            fingers, or four — the action picked, and stays for the person to try it.
            """)

    private static let continueTitle = String(
        localized: "Continue",
        comment: """
            Button on onboarding's first-gesture step once its action is added: moves on, and the \
            action stays. The default button once the person's tap has worked, or when it cannot \
            yet be tried.
            """)
}
