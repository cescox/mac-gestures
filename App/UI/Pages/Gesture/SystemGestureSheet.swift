import enum Recognition.Gesture
import SwiftUI

/// The sheet behind the ⓘ of a row macOS is using: numbered steps to use the gesture in the app,
/// then why, then what is bound. A sheet, not a popover, which closes when System Settings comes
/// forward. The wording is `SystemGestureCopy`'s.
struct SystemGestureSheet: View {
    let gesture: Gesture
    let option: SystemOption

    @Environment(SystemOptions.self) private var systemOptions
    @Environment(BoundActions.self) private var boundActions
    @Environment(\.dismiss) private var dismiss

    /// The partner is the option sharing `option`'s key that is also on; the steps then name both.
    private var copy: SystemGestureCopy {
        SystemGestureCopy(
            option: option, fingers: gesture.fingers, partner: systemOptions.partner(of: option),
            bound: boundActions[gesture].map(OfferedActions.name(of:)))
    }

    /// Matches the action sheet's width, wide enough that the longest instruction wraps to two
    /// lines.
    private static let width: CGFloat = MappingSheet.width

    var body: some View {
        let copy = copy
        GestureSheetLayout(gesture: gesture, width: Self.width) {
            VStack(alignment: .leading, spacing: 12) {
                Text(copy.title)
                    .font(.headline)
                VStack(alignment: .leading, spacing: 6) {
                    Text(copy.leadIn)
                    // Numbers in a column of their own, so a wrapped step keeps its words under its
                    // words.
                    Grid(alignment: .topLeading, horizontalSpacing: 6, verticalSpacing: 4) {
                        ForEach(Array(copy.steps.enumerated()), id: \.offset) { number, step in
                            GridRow {
                                Text(Self.numbered(number + 1))
                                    .gridColumnAlignment(.trailing)
                                Text(step)
                            }
                        }
                    }
                }
                Text(copy.why)
                    .foregroundStyle(.secondary)
                if let waiting = copy.waiting {
                    Text(waiting)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .scenePadding(.horizontal)
            .padding(.vertical)
        } buttons: {
            Spacer()
            Button(Self.notNow) { dismiss() }
            OpenSettingsButton(location: option.location)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
        // One named container, so VoiceOver lands on something with a name.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(copy.title)
    }

    private static func numbered(_ number: Int) -> String {
        String(
            localized: "\(number).",
            comment: """
                The number before each step on the sheet, as "1." — the value is the step's \
                place in the list.
                """)
    }

    // MARK: - Buttons

    private static let notNow = String(
        localized: "Not Now",
        comment: """
            Button that puts away the sheet saying which macOS setting has a gesture, without \
            changing anything. Named as macOS names it in its own prompts.
            """)
}
