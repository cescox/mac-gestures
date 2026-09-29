// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import SwiftUI

/// One row of a gesture page: its name, what it does and a chevron, or a note that macOS is
/// using it. The whole row is one button opening the gesture's sheet, and owns the rule by which
/// a row lights and drives the pad. Rows stand on a `Footprint` so they share one height, and the
/// fill is grown by `inset`, which the page measures.
struct GestureRow: View {
    let gesture: Gesture
    @Binding var highlighted: Gesture?
    let inset: CGFloat

    @Environment(SystemOptions.self) private var systemOptions
    @Environment(BoundActions.self) private var boundActions
    @Environment(\.shortcuts) private var shortcuts

    @State private var isEditing = false
    @State private var isConfirmingRemoval = false
    @State private var isExplaining = false

    var body: some View {
        Group {
            if let owner = systemOptions.owner(of: gesture) {
                taken(by: owner)
            } else {
                mapping(boundActions[gesture])
            }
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

    /// The row of a gesture macOS is using. Anywhere on it opens the explaining sheet, so the row
    /// does not light under the pointer and then do nothing when clicked.
    private func taken(by option: SystemOption) -> some View {
        Button { isExplaining = true } label: {
            LabeledContent {
                SystemGestureNote()
            } label: {
                Text(gesture.shortName)
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(Pressed(inset: inset))
        .accessibilityLabel(gesture.shortName)
        .accessibilityValue(SystemGestureNote.line)
        .help(SystemGestureNote.moreInfo)
        .sheet(isPresented: $isExplaining) {
            SystemGestureSheet(gesture: gesture, option: option)
        }
        // On this row rather than inside the note, for the reason the mapping row's is below.
        .preference(key: GesturePage.SheetOpen.self, value: isExplaining)
    }

    /// The row as a button: the gesture's name, what it does, the chevron.
    private func mapping(_ action: Action?) -> some View {
        Button { isEditing = true } label: {
            LabeledContent {
                // On the footprint's baseline, which the row's title stands on: centred, a value
                // with a keycap sat a point below the title.
                ZStack(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) {
                    Footprint()
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if let action {
                            ActionLabel(action: action)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(Self.noAction)
                                .foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .imageScale(.small)
                            .foregroundStyle(.tertiary)
                            .centredOnCapitals()
                    }
                }
            } label: {
                // Full ink: inside a form, a button's label is drawn dimmed otherwise.
                Text(gesture.shortName)
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(Pressed(inset: inset))
        .accessibilityLabel(gesture.shortName)
        .accessibilityValue(action.map { ActionLabel.spoken($0, shortcuts: shortcuts) } ?? Self.noAction)
        .contextMenu {
            Button(action == nil ? Self.addAction : Self.changeAction) { isEditing = true }
            if action != nil {
                Divider()
                Button(MappingSheet.removeAction) { isConfirmingRemoval = true }
            }
        }
        .confirmingRemoval(of: gesture, isPresented: $isConfirmingRemoval) {
            boundActions[gesture] = nil
        }
        .sheet(isPresented: $isEditing) {
            MappingSheet(gesture: gesture, saved: action)
        }
        // Here, not on the row as a whole: a preference set outside another replaces it, and the
        // note of a row macOS has sets its own.
        .preference(key: GesturePage.SheetOpen.self, value: isEditing)
    }

    /// Darker than the hover fill while held, so a click registers before the sheet arrives.
    private struct Pressed: ButtonStyle {
        let inset: CGFloat

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .contentShape(Rectangle())
                .background {
                    if configuration.isPressed { Rectangle().fill(.quaternary).padding(-inset) }
                }
        }
    }

    /// What a gesture with nothing chosen says, and what VoiceOver reads as the row's value. No
    /// ellipsis: the chevron already says a sheet follows.
    private static let noAction = String(
        localized: "Add Action",
        comment: "On a gesture row nothing is bound to, in grey where the action would be, before the chevron; also what VoiceOver reads as the row's value. Clicking the row opens the sheet that chooses the action.")

    private static let addAction = String(
        localized: "Add Action…",
        comment: "Item in the secondary-click menu of a gesture row nothing is bound to. Opens the sheet that chooses the action; the ellipsis says a window follows.")

    private static let changeAction = String(
        localized: "Change Action…",
        comment: "Item in the secondary-click menu of a gesture row with an action. Opens the sheet that changes it; the ellipsis says a window follows.")
}

/// Says macOS is using the gesture, ending in an ⓘ (a picture only; the row is the button).
/// It names no setting: long names would wrap some rows.
private struct SystemGestureNote: View {
    var body: some View {
        // On the footprint, so the row is as tall as the others; without it rows below moved.
        ZStack(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) {
            Footprint()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Self.line)
                    .foregroundStyle(.secondary)
                Image(systemName: "info.circle")
                    .font(Self.glyph)
                    .foregroundStyle(.secondary)
                    .centredOnCapitals()
            }
        }
    }

    private static let glyph: Font = .title3

    fileprivate static let line = String(
        localized: "Used by macOS",
        comment: """
            In place of a gesture row's action while a macOS setting has that gesture; the \
            row's own label names the gesture. Kept short on purpose, so the row stays one line \
            — which setting, and what to do, is behind the ⓘ beside it.
            """)

    fileprivate static let moreInfo = String(
        localized: "More Info…",
        comment: """
            Help tag of a gesture row while a macOS setting has that gesture. Clicking the row \
            opens the sheet saying which setting has it and what to set it to; the ellipsis says \
            another window follows.
            """)
}

/// What every row stands on, so all are one height: as tall as the General page's switch rows.
private struct Footprint: View {
    var body: some View {
        // Read here, since the guide's closure is `@Sendable`; rounded so the words sit on a whole
        // point at every display scale.
        let baseline = (Self.height / 2 + capitalsHalfHeight).rounded()
        Color.clear
            .frame(width: 0, height: Self.height)
            .alignmentGuide(.firstTextBaseline) { _ in baseline }
    }

    private static let height: CGFloat = 20
}
