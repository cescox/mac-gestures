import enum Recognition.Gesture
import SwiftUI

/// What one gesture is bound to, as the row's trailing half: what the picked entry still needs, the
/// picker, and a round − or + button. The row holds a state the store cannot: between picking *Key
/// Combination…* and pressing keys nothing is bound; only a bound action reaches the disk. An unset
/// row builds no pop-up, costly to lay out; it holds the footprint.
struct ActionControls: View {
    let gesture: Gesture
    @Environment(BoundActions.self) private var boundActions
    @Environment(\.shortcuts) private var shortcuts

    /// The question the row is in the middle of; nil once the store can answer for itself.
    @State private var asking: Asking?

    /// The list an unset row pops, kept across renders so one already built is not built again, and
    /// the view behind the caption and the + it pops from.
    @State private var list = EntriesMenu()
    @State private var anchor = MenuAnchor.Holder()

    /// What made the pick that set the row, when that pick was the whole answer: a keyboard pick
    /// leaves the keyboard on the pop-up it put there.
    @State private var answeredWith: Input?

    /// An entry picked and not yet filled in, what picked it, and which asking it is. `count` makes
    /// one asking a different value from the next, so picking the entry already in force builds its
    /// control again to ask again. Not `private`: a test cannot reach the rule `.id(asking)` rests
    /// on.
    struct Asking: Hashable {
        let id: String
        let input: Input
        let count: Int

        /// What a pick leaves the row asking: nothing where the entry is the whole answer, else a
        /// new asking, new even for the entry already in force.
        init?(picking offer: OfferedActions.Offer, with input: Input, after previous: Asking?) {
            guard offer.asks != nil else { return nil }
            id = offer.id
            self.input = input
            count = (previous?.count ?? 0) + 1
        }
    }

    /// No frame around any of these: each control is as wide as what it holds, and the row pushes
    /// the group to its right edge. A `maxWidth` frame is a floor as much as a ceiling inside an
    /// `HStack`, so a ceiling must be asked for its ideal width too: `fixedSize`, where
    /// `ActionParameter` needs one.
    var body: some View {
        HStack(spacing: Self.gap) {
            if let asks = shown?.asks {
                ActionParameter(asks: asks, action: bound, pickedWith: asking?.input) {
                    boundActions[gesture] = $0
                }
                .id(asking)
            }
            if let shown {
                ActionPicker(
                    groups: Self.groups(shortcuts: shortcuts),
                    selection: shown.id,
                    picked: pick,
                    pickedWith: answeredWith,
                    opensWhenPicked: false)
            } else {
                // Over the pop-up's footprint, so the row stands exactly as a row with one does.
                ZStack(alignment: .trailing) {
                    ActionPicker.footprint
                    caption
                }
            }
            // One button that changes its face: a swap builds the new one unpressed under a held
            // pointer.
            RowButton(removing: shown != nil, action: shown != nil ? clear : add)
        }
        // Behind the caption and the + together, so the list ends where the + ends.
        .background {
            if shown == nil { MenuAnchor(holder: anchor) }
        }
    }

    private var caption: some View {
        Button(RowButton.addAction, action: add)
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
        if let stored, stored.asks == nil { return stored }
        if let picking, let picked = OfferedActions.offer(id: picking) { return picked }
        return stored
    }

    private func pick(_ pick: ActionPicker.Pick) {
        guard let offer = OfferedActions.offer(id: pick.id) else { return }
        boundActions[gesture] = Self.action(picking: offer, over: shown, holding: bound)
        asking = Asking(picking: offer, with: pick.input, after: asking)
        answeredWith = Self.answeredWith(picking: offer, with: pick.input)
    }

    /// What a pick hands the pop-up it leaves on the row: its input where the entry is the whole
    /// answer, so a keyboard pick keeps the keyboard; nothing where it asks.
    static func answeredWith(picking offer: OfferedActions.Offer, with input: Input) -> Input? {
        offer.asks == nil ? input : nil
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
        answeredWith = nil
    }

    /// Pops the list from behind the caption and the +, saying what pressed them. On the next turn
    /// of the main queue, not inside the press: the list runs an event loop of its own until it
    /// closes.
    private func add() {
        guard let view = anchor.view else { return }
        let input = Input.current ?? .pointer
        list.groups = Self.groups(shortcuts: shortcuts)
        list.selection = ""
        list.onPick = pick
        DispatchQueue.main.async { list.popUp(from: view, openedWith: input) }
    }

    /// *Run Shortcut…* is greyed only while Shortcuts are known to be empty: a list still being
    /// read would flash. Not `private`, so a test can reach it.
    static func groups(shortcuts: [String]?) -> [ActionPicker.Group] {
        let noShortcuts = shortcuts?.isEmpty == true
        return OfferedActions.groups.map { group in
            ActionPicker.Group(header: group.header, entries: group.offers.map { offer in
                var entry = ActionPicker.Entry(id: offer.id, name: offer.name, keycap: offer.keycap)
                entry.isEnabled = !(offer.asks == .runShortcut && noShortcuts)
                return entry
            })
        }
    }
}

/// A view that draws nothing, behind an unset row's caption and +, for the list to pop from: a
/// SwiftUI button has no AppKit view, and a menu is placed by a view's frame.
private struct MenuAnchor: NSViewRepresentable {
    @MainActor final class Holder {
        weak var view: NSView?
    }

    let holder: Holder

    func makeNSView(context: Context) -> NSView {
        let view = Anchor()
        holder.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    /// Flipped, as a pop-up is; and never hit, so a click between the caption and the + lands on
    /// nothing.
    private final class Anchor: NSView {
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
