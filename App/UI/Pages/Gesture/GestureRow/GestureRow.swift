// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// One row of a gesture page: its name, what it does and a chevron, or a note that macOS or Middle
/// Drag is using it. The whole row is one button opening the gesture's sheet, but for a move's,
/// which is Middle Drag's switch. It owns the rule by which a row lights and drives the pad. Rows
/// stand on a `Footprint` so they share one height, and the fill is grown by `inset`, which the
/// page measures.
struct GestureRow: View {
    let gesture: Gesture
    @Binding var highlighted: Gesture?
    let inset: CGFloat

    @Environment(BoundActions.self) private var boundActions
    @Environment(SystemOptions.self) private var systemOptions
    @Environment(ScrollZoom.self) private var scrollZoom
    @Environment(\.shortcuts) private var shortcuts

    @State private var sheet: Sheet?
    @State private var isConfirmingRemoval = false

    /// Whether the row's button has keyboard focus, which reaches the row as the pointer does.
    @FocusState private var isFocused: Bool

    /// What the row's sheet shows. One sheet per row, presented from outside the row kinds: when
    /// what it explains lets go of the gesture, it goes on in place to what the row was clicked
    /// for, never as a second sheet.
    enum Sheet: Identifiable, Hashable {
        case mapping
        case macOS(SystemOption)
        case middleDrag
        case scrollZoom(KeyCombination.Modifiers)

        /// Constant, so a change of what the sheet shows happens inside the one sheet.
        var id: Int { 0 }

        /// The explanation of why `owner` has the gesture.
        init(explaining owner: BoundActions.Owner) {
            switch owner {
            case let .macOS(option): self = .macOS(option)
            case .middleDrag: self = .middleDrag
            }
        }

        /// What this sheet shows now that `owner` has `gesture`, or nil to close. An explanation
        /// follows the owner, and once nothing has the gesture it goes on to choosing the action;
        /// Middle Drag's own row has none to choose, so there it closes.
        func continuing(
            for gesture: Gesture, owner: BoundActions.Owner?, isScrollZoomOn: Bool
        ) -> Sheet? {
            switch self {
            case .mapping:
                return self
            case .macOS, .middleDrag:
                if let owner { return Sheet(explaining: owner) }
                if case .move = gesture.kind { return nil }
                return .mapping
            case .scrollZoom:
                return isScrollZoomOn ? self : nil
            }
        }
    }

    var body: some View {
        let owner = boundActions.owner(of: gesture)
        return Group {
            switch owner {
            case let owner?:
                taken(by: owner)
            case nil:
                if case .move = gesture.kind {
                    MiddleDragSwitch(gesture: gesture) { sheet = .scrollZoom($0) }
                        .focused($isFocused)
                } else {
                    mapping(boundActions[gesture])
                }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .mapping:
                MappingSheet(gesture: gesture, saved: boundActions[gesture])
            case let .macOS(option):
                SystemGestureSheet(gesture: gesture, copy: explanation(of: option))
            case .middleDrag:
                MiddleDragSheet(gesture: gesture)
            case let .scrollZoom(keys):
                // Read live: the key can be changed in System Settings with the sheet up.
                SystemGestureSheet(
                    gesture: gesture,
                    copy: SystemGestureCopy(scrollZoom: scrollZoom.modifiers ?? keys))
            }
        }
        .onChange(of: sheet?.continuing(
            for: gesture, owner: owner, isScrollZoomOn: scrollZoom.modifiers != nil)
        ) { _, next in
            sheet = next
        }
        .preference(key: GesturePage.SheetOpen.self, value: sheet != nil)
        .highlightedWhenReached(gesture, in: $highlighted, focused: isFocused, inset: inset)
        .background {
            GeometryReader { slot in
                Color.clear.preference(
                    key: GesturePage.Slots.self, value: [slot.frame(in: .named(GesturePage.rows))])
            }
        }
    }

    /// Read live, falling back to the option that opened the sheet: macOS can let go while it is
    /// up, a moment before the sheet moves on.
    private func explanation(of option: SystemOption) -> SystemGestureCopy {
        let options = systemOptions.options(freeing: gesture)
        return SystemGestureCopy(
            gesture: gesture, options: options.isEmpty ? [option] : options,
            bound: boundActions[gesture].map(\.name))
    }

    /// The row of a gesture another has. Anywhere on it opens the explaining sheet, so the row
    /// does not light under the pointer and then do nothing when clicked.
    private func taken(by owner: BoundActions.Owner) -> some View {
        row(spoken: TakenNote.line(owner), opening: Sheet(explaining: owner)) {
            TakenNote(owner: owner)
        }
        .help(TakenNote.moreInfo)
    }

    /// The row of a gesture the app has.
    private func mapping(_ action: Action?) -> some View {
        row(
            spoken: action.map { ActionLabel.spoken($0, shortcuts: shortcuts) } ?? Self.noAction,
            opening: .mapping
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
        }
        .contextMenu {
            Button(action == nil ? Self.addAction : Self.changeAction) { sheet = .mapping }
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

    /// The one shape every row has.
    private func row<Value: View>(
        spoken: String, opening explanation: Sheet, @ViewBuilder value: () -> Value
    ) -> some View {
        Button { sheet = explanation } label: {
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
    }

    /// The size of a row's trailing symbol, the ⓘ and the ⚠︎ alike.
    static let glyph: Font = .title3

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
}

/// Says macOS or Middle Drag is using the gesture, ending in an ⓘ (a picture only; the row is the
/// button). It names no setting: long names would wrap some rows.
private struct TakenNote: View {
    let owner: BoundActions.Owner

    var body: some View {
        RowValue {
            Text(Self.line(owner))
        } glyph: {
            Image(systemName: "info.circle")
                .font(GestureRow.glyph)
                .foregroundStyle(.secondary)
        }
    }

    fileprivate static func line(_ owner: BoundActions.Owner) -> String {
        switch owner {
        case .macOS:
            String(
                localized: "Used by macOS",
                comment: """
                    In place of a gesture row's action while a macOS setting has that gesture; the \
                    row's own label names the gesture. Kept short on purpose, so the row stays one \
                    line — which setting, and what to do, is behind the ⓘ beside it.
                    """)
        case .middleDrag:
            String(
                localized: "Used by Middle Drag",
                comment: """
                    In place of a swipe row's action while Middle Drag is on for that page's finger \
                    count: moving those fingers drags, so the swipe cannot run. The ⓘ beside it \
                    opens the sheet that can turn Middle Drag off.
                    """)
        }
    }

    fileprivate static let moreInfo = String(
        localized: "More Info…",
        comment: """
            Help tag of a gesture row while a macOS setting or Middle Drag has that gesture. \
            Clicking the row opens the sheet saying what has it and what to do; the ellipsis says \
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
