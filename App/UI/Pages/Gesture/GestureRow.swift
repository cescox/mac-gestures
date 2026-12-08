// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// One row of a gesture page: its name, what it does and a chevron, or a note that macOS is
/// using it. The whole row is one button opening the gesture's sheet, and owns the rule by which
/// a row lights and drives the pad. Rows stand on a `Footprint` so they share one height, and the
/// fill is grown by `inset`, which the page measures.
struct GestureRow: View {
    let gesture: Gesture
    @Binding var highlighted: Gesture?
    let inset: CGFloat

    @Environment(BoundActions.self) private var boundActions
    @Environment(SystemOptions.self) private var systemOptions
    @Environment(\.shortcuts) private var shortcuts

    @State private var isEditing = false
    @State private var isConfirmingRemoval = false
    @State private var isExplaining = false

    /// Whether the row's button has keyboard focus, which reaches the row as the pointer does.
    @FocusState private var isFocused: Bool

    var body: some View {
        Group {
            if let owner = systemOptions.owner(of: gesture) {
                taken(by: owner)
            } else {
                mapping(boundActions[gesture])
            }
        }
        .highlightedWhenReached(gesture, in: $highlighted, focused: isFocused, inset: inset)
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
        row(spoken: SystemGestureNote.line, opening: $isExplaining) {
            SystemGestureNote()
        } sheet: {
            SystemGestureSheet(gesture: gesture, option: option)
        }
        .help(SystemGestureNote.moreInfo)
    }

    /// The row of a gesture the app has.
    private func mapping(_ action: Action?) -> some View {
        row(
            spoken: action.map { ActionLabel.spoken($0, shortcuts: shortcuts) } ?? Self.noAction,
            opening: $isEditing
        ) {
            RowValue {
                if let action {
                    ActionLabel(action: action)
                } else {
                    Text(Self.noAction)
                }
            } glyph: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .imageScale(.small)
                    .foregroundStyle(.tertiary)
            }
        } sheet: {
            MappingSheet(gesture: gesture, saved: action)
        }
        .contextMenu {
            Button(action == nil ? Self.addAction : Self.changeAction) { isEditing = true }
            if action != nil {
                Divider()
                // Asks first: unlike the sheet, a menu has no Cancel to take it back.
                Button(Self.removeAction) { isConfirmingRemoval = true }
            }
        }
        .confirmationDialog(Self.removeTitle(gesture), isPresented: $isConfirmingRemoval) {
            Button(Self.remove, role: .destructive) { boundActions[gesture] = nil }
        } message: {
            Text(Self.removeMessage)
        }
    }

    /// The one shape every row has. The open sheet is reported from here, so no row kind can
    /// forget to.
    private func row<Value: View, Sheet: View>(
        spoken: String, opening isOpen: Binding<Bool>,
        @ViewBuilder value: () -> Value, @ViewBuilder sheet: @escaping () -> Sheet
    ) -> some View {
        Button { isOpen.wrappedValue = true } label: {
            LabeledContent {
                value()
            } label: {
                // Full ink: inside a form, a button's label is drawn dimmed otherwise.
                Text(gesture.shortName)
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(Pressed(inset: inset))
        .focused($isFocused)
        .accessibilityLabel(gesture.shortName)
        .accessibilityValue(spoken)
        .reportingSheet(isPresented: isOpen, content: sheet)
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

    private static let removeAction = String(
        localized: "Remove Action…",
        comment: "Item in a gesture row's secondary-click menu that takes the gesture's action off. The ellipsis says a confirmation follows.")

    private static func removeTitle(_ gesture: Gesture) -> String {
        String(
            localized: "Remove the action from \(gesture.shortName) with \(Gesture.title(fingers: gesture.fingers))?",
            comment: "Heading of the confirmation before a gesture's action is taken off from its row's secondary-click menu. The first value is the gesture's name on its page, such as Swipe Up or 2 Taps; the second its finger count as the page is titled, such as Three Fingers.")
    }

    private static let remove = String(
        localized: "Remove",
        comment: "Confirms taking a gesture's action off.")

    private static let removeMessage = String(
        localized: "The gesture will do nothing until you choose another action.",
        comment: "Under the heading of the confirmation before a gesture's action is taken off.")
}

private extension View {
    /// Pointer entry or keyboard focus takes the pad, kept until another row does. The fill is
    /// grown out by `inset`, to the box's hairlines.
    func highlightedWhenReached(
        _ gesture: Gesture, in highlighted: Binding<Gesture?>, focused isFocused: Bool,
        inset: CGFloat
    ) -> some View {
        onHover { if $0 { highlighted.wrappedValue = gesture } }
            .onChange(of: isFocused) { if isFocused { highlighted.wrappedValue = gesture } }
            .background {
                if highlighted.wrappedValue == gesture { Rectangle().fill(.quinary).padding(-inset) }
            }
    }

    /// Presents `content` as a sheet and tells the page it is open. One modifier, because a
    /// preference set outside another replaces it rather than joining it.
    func reportingSheet<Sheet: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Sheet
    ) -> some View {
        sheet(isPresented: isPresented, content: content)
            .preference(key: GesturePage.SheetOpen.self, value: isPresented.wrappedValue)
    }
}

/// Says macOS is using the gesture, ending in an ⓘ (a picture only; the row is the button).
/// It names no setting: long names would wrap some rows.
private struct SystemGestureNote: View {
    var body: some View {
        RowValue {
            Text(Self.line)
        } glyph: {
            Image(systemName: "info.circle")
                .font(Self.glyph)
                .foregroundStyle(.secondary)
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

/// The row's trailing value, on the footprint's baseline, which is the title's: centred instead,
/// a value with a keycap or icon would sit a point low.
private struct RowValue<Copy: View, Glyph: View>: View {
    @ViewBuilder let copy: Copy
    @ViewBuilder let glyph: Glyph

    var body: some View {
        ZStack(alignment: Alignment(horizontal: .trailing, vertical: .firstTextBaseline)) {
            Footprint()
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                copy
                    .foregroundStyle(.secondary)
                glyph
                    .centredOnCapitals()
            }
        }
    }
}

/// What every row stands on, so all are one height: as tall as the General page's switch rows.
private struct Footprint: View {
    var body: some View {
        // Read here, since the guide's closure is `@Sendable`; rounded so the words sit on a whole
        // point at every display scale.
        let baseline = (Self.height / 2 + NSFont.capitalsHalfHeight).rounded()
        Color.clear
            .frame(width: 0, height: Self.height)
            .alignmentGuide(.firstTextBaseline) { _ in baseline }
    }

    private static let height: CGFloat = 20
}
