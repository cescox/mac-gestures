import AppKit
import SwiftUI

/// The pop-up a gesture's sheet chooses from. Closed it hugs its title; open it right-aligns
/// combinations in a column, so `EntryPopUp` owns the real list and draws a title of its own.
struct ActionPicker: View {
    struct Entry: Equatable {
        let id: String
        /// Not `let`, so a closed control can drop the list's ellipsis.
        var name: String
        let keycap: String?
        /// Drawn on the closed control only; the row shows the same icon.
        var icon: ActionIcon? = nil
        /// Greyed where the answer is not there to give, but listed so the list keeps its shape.
        var isEnabled = true
        /// Whether picking it asks for more: the ellipsis in the list, dropped when closed.
        var asks = false
        /// Not said where the keycap is the name drawn again.
        var speaksKeycap = true

        /// The keycap is an image with nothing to read, so it is said after the name.
        var spoken: String {
            guard speaksKeycap, let keycap else { return name }
            return Separator.spoken(name, keycap)
        }
    }

    /// A nil title is a group set apart by its line alone: an empty string would draw a blank row.
    struct Group: Equatable {
        let title: String?
        let entries: [Entry]
    }

    /// The caller needs the input: a control the keyboard picked is where the keyboard should be.
    struct Pick: Equatable {
        let id: String
        let input: PointerOrKeyboard
    }

    let groups: [Group]
    let selection: String
    let picked: (Pick) -> Void

    /// Drawn when `selection` names no entry; a blank control reads as a fault. Nil keeps it blank.
    var prompt: String? = nil

    /// Which input just picked this control, or nil for one that appeared with the window. Picked,
    /// it opens its list at once and, from the keyboard, takes the keyboard first.
    var pickedWith: PointerOrKeyboard? = nil

    /// Needed where entries are the person's own, such as Shortcuts, which can be named anything.
    var maxWidth: CGFloat? = nil

    /// What VoiceOver calls the control where no form row names it, as on onboarding.
    var title: String? = nil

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
            button.setAccessibilityLabel(picker.title)
            button.prompt = picker.prompt
            button.groups = picker.groups
            if button.shownID != picker.selection { button.show(picker.selection) }
            // The focus before the entries: the ring is on the control by the time its menu is up.
            button.pickedWith = picker.pickedWith
            if picker.pickedWith != nil, picker.hasEntries { button.openOnce() }
        }

        /// The title's width, not the widest entry's, capped at the ceiling if any.
        func sizeThatFits(_ proposal: ProposedViewSize, nsView: EntryPopUp, context: Context) -> CGSize? {
            var size = nsView.intrinsicContentSize
            if let ceiling = picker.maxWidth { size.width = min(size.width, ceiling) }
            return size
        }
    }
}

extension ActionPicker.Entry {
    @MainActor init(id: String, name: String, showing action: Action) {
        self.init(id: id, name: name, keycap: ActionLabel.keycap(of: action))
        icon = ActionIcon(of: action)
        speaksKeycap = ActionLabel.speaksKeys(of: action)
    }
}
