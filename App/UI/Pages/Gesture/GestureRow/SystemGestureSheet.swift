import struct Recognition.Gesture
import SwiftUI

/// The sheet behind the ⓘ of a row macOS is using, or the ⚠︎ of a Middle Drag row Zoom's scroll
/// gesture interrupts: numbered steps to use the gesture in the app, then why, then what is bound.
/// A sheet, not a popover, which closes when System Settings comes forward.
struct SystemGestureSheet: View {
    let gesture: Gesture
    let copy: SystemGestureCopy

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GestureSheetLayout(gesture: gesture) {
            VStack(alignment: .leading, spacing: 12) {
                Text(copy.title)
                    .font(.headline)
                VStack(alignment: .leading, spacing: 6) {
                    Text(copy.message)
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
                if let line = copy.line {
                    Text(line)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .scenePadding(.horizontal)
            .padding(.vertical)
        } buttons: {
            Spacer()
            Button(Self.notNow) { dismiss() }
            OpenSystemSettingsButton(location: copy.location)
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
