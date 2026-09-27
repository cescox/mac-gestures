import AppKit
import SwiftUI

/// The control on a row that shows what is bound and lets it be changed. Closed it hugs what it
/// shows; open it right-aligns combinations in a column, so `EntryPopUp` has a menu of one item,
/// the label, and an `EntriesMenu` is popped by hand.
struct ActionPicker: View {
    /// `keycap` is already symbols for display, such as ⌥⇧⌘V: the caller writes combinations.
    struct Entry: Equatable {
        let id: String
        let name: String
        let keycap: String?
        /// Greyed where the answer is not there to give, but listed so the list keeps its shape.
        var isEnabled = true

        /// The keycap is an image with nothing to read, so it is said after the name.
        var spoken: String { keycap.map { Separator.spoken(name, $0) } ?? name }
    }

    /// Entries under one heading, with a line above every group but the first. A nil header is a
    /// group set apart by its line alone: an empty string would draw a blank row.
    struct Group: Equatable {
        let header: String?
        let entries: [Entry]
    }

    /// The caller needs the input: a control the keyboard picked is where the keyboard should be.
    struct Pick: Equatable {
        let id: String
        let input: Input
    }

    let groups: [Group]
    let selection: String
    let picked: (Pick) -> Void

    /// Drawn when `selection` names no entry; a blank control reads as a fault. Nil keeps it blank.
    var prompt: String? = nil

    /// Which input just picked this control, or nil for one that appeared with the window. Picked,
    /// it opens its list at once and, from the keyboard, takes the keyboard first.
    var pickedWith: Input? = nil

    /// Whether a picked control shows its entries: true for a question, false for an answer. The
    /// row's own pop-up is an answer, so opening it again would ask twice.
    var opensWhenPicked = true

    /// Needed where entries are the person's own, such as Shortcuts, which can be named anything.
    var maxWidth: CGFloat? = nil

    // MARK: The view

    /// The baseline of a plain title, whatever it carries: SwiftUI reads an AppKit control's
    /// baseline from its title, and a keycap would make a row sit lower.
    var body: some View {
        // Read here: the guide's closure is `@Sendable` and the static is main-actor.
        let baseline = Self.baseline
        Control(picker: self)
            .alignmentGuide(.firstTextBaseline) { _ in baseline }
    }

    private static let baseline: CGFloat = plain.firstBaselineOffsetFromTop

    /// The room and baseline of a picker, drawn as nothing, for a row with none. Not a hidden
    /// picker: a hosted AppKit control makes a page slow to open.
    static var footprint: some View {
        let baseline = Self.baseline
        return Color.clear
            .frame(width: 0, height: height)
            .alignmentGuide(.firstTextBaseline) { _ in baseline }
    }

    /// How tall the control is: AppKit's frame is taller than the bezel, and every row holds a
    /// picker or `footprint`, so every row is held to this rather than to a number.
    static let height: CGFloat = plain.intrinsicContentSize.height

    private static let plain: EntryPopUp = {
        let button = EntryPopUp()
        button.prompt = "Aa"
        button.show("")
        return button
    }()

    private var hasEntries: Bool { groups.contains { !$0.entries.isEmpty } }

    private struct Control: NSViewRepresentable {
        let picker: ActionPicker

        func makeNSView(context: Context) -> EntryPopUp {
            let button = EntryPopUp()
            updateNSView(button, context: context)
            return button
        }

        func updateNSView(_ button: EntryPopUp, context: Context) {
            button.onPick = picker.picked
            // Before the groups and the selection, both of which draw the label.
            button.isCapped = picker.maxWidth != nil
            button.prompt = picker.prompt
            button.groups = picker.groups
            if button.shownID != picker.selection { button.show(picker.selection) }
            if let pickedWith = picker.pickedWith {
                // The focus first, so the ring is on the control by the time its menu is up.
                if pickedWith == .keyboard { button.focusOnce() }
                if picker.opensWhenPicked, picker.hasEntries { button.openOnce() }
            }
        }

        /// A pop-up reports its widest item, never the one on show. Here the one item is the label,
        /// so that figure already carries the insets and chevron; only the ceiling is added.
        func sizeThatFits(_ proposal: ProposedViewSize, nsView: EntryPopUp, context: Context) -> CGSize? {
            var size = nsView.intrinsicContentSize
            if let ceiling = picker.maxWidth { size.width = min(size.width, ceiling) }
            return size
        }
    }
}
