// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// The sheet behind the ⓘ of a swipe row Middle Drag is using: why the swipe cannot run, and a
/// button to turn Middle Drag off. Turned off, the row's sheet goes on to choosing the swipe's
/// action, as every explanation does once its owner lets go.
struct MiddleDragSheet: View {
    let gesture: Gesture

    @Environment(BoundActions.self) private var boundActions
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GestureSheetLayout(gesture: gesture) {
            VStack(alignment: .leading, spacing: 12) {
                Text(Self.title)
                    .font(.headline)
                Text(Self.message(fingers: gesture.fingers))
                if let bound = boundActions[gesture] {
                    Text(Self.line(bound: bound.name))
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .scenePadding(.horizontal)
            .padding(.vertical)
        } buttons: {
            Spacer()
            Button(Self.notNow) { dismiss() }
            Button(Self.turnOff) {
                boundActions[.move(fingers: gesture.fingers)] = nil
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        // One named container, so VoiceOver lands on something with a name.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.title)
    }

    private static let title = String(
        localized: "Middle Drag is using this swipe",
        comment: """
            Heading of the sheet behind the ⓘ on a swipe row while Middle Drag is on for that \
            page's finger count; the row itself names the direction and the page the count.
            """)

    private static func message(fingers: Int) -> String {
        switch fingers {
        case 3:
            String(
                localized: "While Middle Drag is on, moving three fingers holds the middle mouse button, so this swipe would also run on every drag.",
                comment: """
                    The explanation on the sheet behind a swipe row of the Three Fingers page \
                    while Middle Drag is on there: why a swipe bound here would run on every drag.
                    """)
        case 4:
            String(
                localized: "While Middle Drag is on, moving four fingers holds the middle mouse button, so this swipe would also run on every drag.",
                comment: """
                    The explanation on the sheet behind a swipe row of the Four Fingers page \
                    while Middle Drag is on there: why a swipe bound here would run on every drag.
                    """)
        default:
            String(
                localized: "While Middle Drag is on, moving five fingers holds the middle mouse button, so this swipe would also run on every drag.",
                comment: """
                    The explanation on the sheet behind a swipe row of the Five Fingers page \
                    while Middle Drag is on there: why a swipe bound here would run on every drag.
                    """)
        }
    }

    private static func line(bound: String) -> String {
        String(
            localized: "“\(bound)” stays set and works again once Middle Drag is off.",
            comment: """
                The last line of the sheet behind a swipe row Middle Drag is using, while an \
                action is bound to that swipe: that the action is kept and runs again once Middle \
                Drag is off. The value is the action's name as its row shows it.
                """)
    }

    private static let notNow = String(
        localized: "Not Now",
        comment: """
            Button that puts away the sheet saying Middle Drag is using a swipe, leaving Middle \
            Drag on. Named as macOS names it in its own prompts.
            """)

    private static let turnOff = String(
        localized: "Turn Off Middle Drag",
        comment: """
            Default button of the sheet behind a swipe row Middle Drag is using: turns Middle Drag \
            off for that finger count, and the sheet goes on to choosing the swipe's action.
            """)
}
