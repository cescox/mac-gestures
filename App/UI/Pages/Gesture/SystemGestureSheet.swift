import AppKit
import enum Recognition.Gesture
import SwiftUI

/// The sheet behind the ⓘ of a row macOS is using: numbered steps to use the gesture in the app,
/// then why, then what is bound. A sheet, not a popover, which closes when System Settings comes
/// forward. The wording is `SystemGestureCopy`'s.
struct SystemGestureSheet: View {
    let gesture: Gesture
    let option: SystemGesture

    @Environment(SystemGestures.self) private var systemGestures
    @Environment(BoundActions.self) private var boundActions
    @Environment(\.dismiss) private var dismiss

    /// The partner is the option sharing `option`'s key that is also on; the steps then name both.
    private var copy: Copy {
        Copy(
            option: option, fingers: gesture.fingers, partner: systemGestures.partner(of: option),
            bound: boundActions[gesture].map(OfferedActions.name(of:)))
    }

    /// Wide enough that the longest instruction breaks into two lines, not three.
    private static let width: CGFloat = 420

    var body: some View {
        let copy = copy
        // Zero: each piece brings its own gap.
        VStack(alignment: .leading, spacing: 0) {
            Text(copy.title)
                .font(.headline)
                .scenePadding([.horizontal, .top])

            VStack(alignment: .leading, spacing: 12) {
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

            Divider()
            HStack {
                Spacer()
                Button(Self.notNow) { dismiss() }
                Button(Self.openTrackpadSettings) { NSWorkspace.shared.open(Self.pane) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .scenePadding(.horizontal)
            .padding(.vertical)
        }
        .multilineTextAlignment(.leading)
        .frame(width: Self.width)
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

    private static let openTrackpadSettings = String(
        localized: "Open Trackpad Settings…",
        comment: """
            The sheet's button that opens System Settings at the Trackpad pane; the ellipsis \
            says another window follows.
            """)

    private static let notNow = String(
        localized: "Not Now",
        comment: """
            Button that puts away a sheet offering the way to System Settings — the permission \
            ask, and the one saying which macOS setting has a gesture — without changing \
            anything. Named as macOS names it in its own prompts.
            """)

    /// The old preference-pane identifier, which macOS keeps wired to the modern pane.
    /// Force-unwrapped: a literal that will not parse is a typo, and fails on the first press.
    private static let pane = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad")!
}
