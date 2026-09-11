import struct Recognition.Gesture
import SwiftUI

/// What one gesture is bound to, as the row's trailing half: what the picked entry still needs,
/// the picker, and a round button, the − that takes it off or the + that starts it.
/// Holds a state the store cannot: between picking *Key Combination…* and pressing keys nothing
/// is bound. An unset row shows a caption and a +; its picker stays laid out, undrawn.
struct ActionRow: View {
    let gesture: Gesture
    let boundActions: BoundActions
    let shortcuts: [String]?

    /// The question the row is in the middle of; nil once the store can answer for itself.
    @State private var asking: Asking?

    /// A count, not a flag: a second click after the list was dismissed must open it again.
    @State private var openRequests = 0

    /// Read off layout: the list of an unset row ends where the + ends, and the bordered style
    /// decides the circle's size.
    @State private var buttonWidth: CGFloat = 0

    @State private var addedWith = ActionPicker.Input.pointer

    /// An entry picked and not yet filled in. The count makes each asking a different value, so
    /// picking the entry already in force asks again.
    private struct Asking: Equatable, Hashable {
        let id: String
        let input: ActionPicker.Input
        let count: Int
    }

    /// No frame around these: each control is as wide as what it holds. A `maxWidth` frame is a
    /// floor too, since in an `HStack` it takes every point offered; ask a ceiling for its ideal
    /// width instead (`fixedSize`).
    var body: some View {
        HStack(spacing: Self.gap) {
            if let detail = shown?.detail {
                ActionDetail(detail: detail, action: bound, pickedWith: asking?.input, shortcuts: shortcuts) {
                    boundActions[gesture] = $0
                }
                .id(asking)
            }
            // The caption stands where the picker is, so the list popped from its frame covers the
            // words.
            ZStack(alignment: .trailing) {
                ActionPicker(
                    groups: Self.groups(shortcuts: shortcuts),
                    selection: shown?.id ?? "",
                    picked: pick,
                    openRequests: openRequests,
                    openedWith: addedWith,
                    isHidden: shown == nil,
                    listOverhang: Self.gap + buttonWidth)
                if shown == nil { caption }
            }
            // One button that changes its face: a swap builds the new one unpressed under a held
            // pointer.
            RowButton(removing: shown != nil, action: shown != nil ? clear : add)
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { buttonWidth = $0 }
        }
    }

    private var caption: some View {
        Button(Self.addAction, action: add)
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            // The caption is the + a second time, so it is neither a Tab stop nor spoken.
            .focusable(false)
            .accessibilityHidden(true)
    }

    private static let gap: CGFloat = 8

    private var bound: Action? { boundActions[gesture] }

    private var shown: OfferedActions.Offer? { Self.offer(bound: bound, picking: asking?.id) }

    /// What the row shows: the entry naming the stored action, else the one being picked, else what
    /// is stored; nil for a row nobody has set. A recording that spells a preset becomes that
    /// entry, so one binding never looks two ways. Not `private`, so a test can reach it; `flatMap`
    /// with a `@MainActor` method crashes the compiler.
    static func offer(bound: Action?, picking: String?) -> OfferedActions.Offer? {
        let stored = OfferedActions.offer(for: bound)
        if let stored, stored.detail == nil { return stored }
        if let picking, let picked = OfferedActions.offer(id: picking) { return picked }
        return stored
    }

    /// The picker's word on a set row, the +'s on an unset one: there the picker is hidden and
    /// only the + had the focus.
    private func pick(_ pick: ActionPicker.Pick) {
        guard let offer = OfferedActions.offer(id: pick.id) else { return }
        let input = shown == nil ? addedWith : pick.input
        boundActions[gesture] = Self.action(picking: offer, over: shown, holding: bound)
        asking = offer.detail == nil
            ? nil
            : Asking(id: pick.id, input: input, count: (asking?.count ?? 0) + 1)
    }

    /// What a pick leaves bound. The entry already in force keeps what it holds: re-picking
    /// *Open App…* on a row showing *Firefox* asks for the panel back, and binding would
    /// throw the application away.
    static func action(picking picked: OfferedActions.Offer,
                       over shown: OfferedActions.Offer?,
                       holding bound: Action?) -> Action? {
        picked.id == shown?.id ? bound : picked.action
    }

    private func clear() {
        boundActions[gesture] = nil
        asking = nil
    }

    /// Opens the list and notes what pressed the +: the hidden picker never has the focus, so the
    /// current event is the only record of the press.
    private func add() {
        addedWith = NSApp.currentEvent?.type.isKeyboard == true ? .keyboard : .pointer
        openRequests += 1
    }

    /// *Run Shortcut…* is greyed only while Shortcuts are known to be empty: a list still being
    /// read would flash. Not `private`, so a test can reach it.
    static func groups(shortcuts: [String]?) -> [ActionPicker.Group] {
        let noShortcuts = shortcuts?.isEmpty == true
        return OfferedActions.groups.map { group in
            ActionPicker.Group(header: group.header, entries: group.offers.map { offer in
                var entry = ActionPicker.Entry(id: offer.id, name: offer.name, combination: offer.combination)
                entry.isEnabled = !(offer.detail == .shortcutName && noShortcuts)
                return entry
            })
        }
    }

    /// One string for the caption, the help tag and VoiceOver: one control drawn twice.
    fileprivate static let addAction = String(
        localized: "Add Action…",
        comment: "On a gesture row nothing is bound to: the dim caption beside the +, the +'s help tag, and what VoiceOver says for it. Clicking either opens the list of actions; the trailing ellipsis says a choice follows, and belongs in every translation.")

    fileprivate static let removing = String(
        localized: "Remove Action",
        comment: "Help tag and VoiceOver, for the − that takes the action back off a gesture row.")
}

/// The round button that ends a row: the − that takes the action off, or the + that starts one,
/// as in Finder's search bar. Told apart by shape, not colour.
private struct RowButton: View {
    let removing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: removing ? "minus" : "plus")
                // One frame for both glyphs: `minus` is drawn shorter than `plus`, so the buttons
                // would differ.
                .frame(width: Self.glyph, height: Self.glyph)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .help(label)
        .accessibilityLabel(label)
    }

    private var label: String { removing ? ActionRow.removing : ActionRow.addAction }

    /// Just over a glyph's height: equalises the two without padding the circle past the pop-up.
    private static let glyph: CGFloat = 14
}

private extension NSEvent.EventType {
    var isKeyboard: Bool { self == .keyDown || self == .keyUp }
}
