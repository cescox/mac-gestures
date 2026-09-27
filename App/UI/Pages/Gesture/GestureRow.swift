// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import SwiftUI

/// One row of a box on a gesture page: the gesture's name, then what it is bound to or a note
/// that macOS is using it, and the one rule by which a row lights and drives the pad. It asks
/// which macOS option has the gesture, never the store's status, which is nil when unbound.
/// Every row is one height, the pop-up's, so nothing moves when a row changes kind.
struct GestureRow: View {
    let gesture: Gesture
    @Binding var highlighted: Gesture?
    let inset: CGFloat

    @Environment(SystemOptions.self) private var systemOptions

    var body: some View {
        LabeledContent {
            Group {
                if let owner = systemOptions.owner(of: gesture) {
                    SystemGestureNote(gesture: gesture, option: owner)
                } else {
                    ActionControls(gesture: gesture)
                }
            }
        } label: {
            Text(gesture.shortName)
        }
        .onHover { if $0 { highlighted = gesture } }
        .background {
            if highlighted == gesture { Rectangle().fill(.quinary).padding(-inset) }
        }
        .background {
            GeometryReader { slot in
                Color.clear.preference(
                    key: GesturePage.Slots.self, value: [slot.frame(in: .named(GesturePage.rows))])
            }
        }
    }
}

/// Says macOS is using the gesture, ending in the ⓘ that opens `SystemGestureSheet`. It names no
/// setting: the long names would wrap some rows onto two lines.
private struct SystemGestureNote: View {
    let gesture: Gesture
    let option: SystemOption

    @State private var explaining = false

    var body: some View {
        HStack {
            // Over a picker's footprint, so the title lines up as with a picker; without it rows
            // below moved.
            ZStack(alignment: .trailing) {
                ActionPicker.footprint
                // One `Text`, so a screen reader gets the sentence whole.
                Text(Self.line)
            }
            // In the ±'s own slot, so the row is the height of every other and the glyph sits where
            // the ± does.
            ZStack {
                RowButton.footprint
                button
            }
        }
        .sheet(isPresented: $explaining) {
            SystemGestureSheet(gesture: gesture, option: option)
        }
    }

    private var button: some View {
        Button { explaining = true } label: {
            Image(systemName: "info.circle")
                .font(Self.glyph)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help(Self.moreInfo)
        .accessibilityLabel(Self.moreInfo)
    }

    private static let glyph: Font = .title3

    private static let line = String(
        localized: "Used by macOS",
        comment: """
            In place of a gesture row's controls while a macOS setting has that gesture; the \
            row's own label names the gesture. Kept short on purpose, so the row stays one line \
            — which setting, and what to do, is behind the ⓘ beside it.
            """)

    private static let moreInfo = String(
        localized: "More Info…",
        comment: """
            Help tag and VoiceOver label of the round ⓘ ending the line that says macOS is using \
            a gesture. Opens the sheet saying which setting has it and what to set it to; the \
            ellipsis says another window follows.
            """)
}
