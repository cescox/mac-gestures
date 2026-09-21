import AppKit
import SwiftUI

/// The control on a row that shows what is bound and lets it be changed. Closed it hugs what it
/// shows; open it right-aligns combinations in a column, so `LabelOnlyPopUp` has a menu of one
/// item, the label, and the entries pop by hand.
struct ActionPicker: View {
    /// One choosable entry. `combination` is already spelled for display, `⌥⇧⌘V`: how it is spelled
    /// is the caller's business.
    struct Entry: Equatable {
        let id: String
        let name: String
        let combination: String?
        /// Greyed where the answer is not there to give, but listed so the list keeps its shape.
        var isEnabled = true

        /// The keycap is an image with nothing to read, so it is said after the name.
        var spoken: String { combination.map { "\(name), \($0)" } ?? name }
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

    /// What a pick was made with. The pointer never gives a pop-up the focus, so the picker being
    /// first responder means the keyboard.
    enum Input {
        case pointer, keyboard
    }

    let groups: [Group]
    let selection: String
    let picked: (Pick) -> Void

    /// Drawn when `selection` names no entry; a blank control reads as a fault. Nil keeps it blank.
    var prompt: String? = nil

    /// Whether the control shows its entries as soon as it appears. For a control that appeared
    /// because somebody asked the question it answers; never one that is offering, or a page of
    /// unset rows would have menus fighting to open.
    var opensOnAppear: Bool = false

    /// Whether the control takes the keyboard on appearing, so Tab moves on from it after a key
    /// pick.
    var takesFocusOnAppear: Bool = false

    /// How many times something outside asked for the entries; each change shows them once.
    var openRequests: Int = 0

    /// What made the latest request; a keyboard request lands the list on its first entry.
    var openedWith: Input = .pointer

    /// Laid out but not drawn, so a row with no entry is as tall as one with. Not `hidden()`: it
    /// cannot follow a value without rebuilding the picker, which blinks.
    var isHidden: Bool = false

    /// How far past the trailing edge the list ends while no entry is in force; it aligns to the
    /// edge of the + that opened it.
    var listOverhang: CGFloat = 0

    /// How wide the closed control may get, or nil for as wide as what it shows. Needed where
    /// entries are the person's own, such as Shortcuts, which can be named anything.
    var maxWidth: CGFloat? = nil

    // MARK: Drawing

    private static let nameFont = NSFont.menuFont(ofSize: 0)
    private static let comboFont = NSFont.menuFont(ofSize: NSFont.systemFontSize(for: .small))

    /// What the button draws: the name, a constant gap, then the combination as a keycap. No tab
    /// stop: in a control sized to its content a tab collapses to the next default interval, so the
    /// gap would step with the name's length. `enabled` and the appearance reach the keycap because
    /// AppKit greys only the title text, not the image inside it.
    static func label(for entry: Entry, enabled: Bool = true, capped: Bool = false,
                      under appearance: NSAppearance) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [.font: nameFont]
        // Only where there is a ceiling: AppKit draws the ellipsis once the cell is narrower than
        // its title.
        if capped {
            let truncating = NSMutableParagraphStyle()
            truncating.lineBreakMode = .byTruncatingTail
            attributes[.paragraphStyle] = truncating
        }
        let text = NSMutableAttributedString(
            string: entry.combination == nil ? entry.name : "\(entry.name)   ",
            attributes: attributes)
        if let combination = entry.combination {
            append(keycap(combination, ink: enabled ? .labelColor : .disabledControlTextColor, under: appearance),
                   to: text)
        }
        return text
    }

    /// The entries, grouped under headings, each combination right-aligned in a column. Read an
    /// entry's id from `representedObject`, never `title`: with an `attributedTitle`, AppKit
    /// synthesises `title` from the drawn string. Never set `keyEquivalent`: it is live, so ⌘C
    /// would fire.
    static func entriesMenu(for groups: [Group], under appearance: NSAppearance) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let column = NSMutableParagraphStyle()
        column.tabStops = [NSTextTab(textAlignment: .right, location: columnStop(for: groups), options: [:])]

        for (index, group) in groups.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            if let header = group.header { menu.addItem(.sectionHeader(title: header)) }
            for entry in group.entries {
                let item = NSMenuItem(title: entry.name, action: nil, keyEquivalent: "")
                if entry.combination != nil {
                    item.attributedTitle = entryTitle(for: entry, column: column, highlighted: false,
                                                      under: appearance)
                }
                item.representedObject = entry.id
                item.isEnabled = entry.isEnabled
                // Both, because they are read in different places: a menu item is announced from
                // its title, the button's value from its label. With only the label set the menu
                // read the keycap attachment.
                item.setAccessibilityTitle(entry.spoken)
                item.setAccessibilityLabel(entry.spoken)
                menu.addItem(item)
            }
        }
        return menu
    }

    /// The name carries no colour, so AppKit whitens it on the hovered row; the keycap is a bitmap,
    /// so it is drawn for the row it goes onto.
    static func entryTitle(for entry: Entry, column: NSParagraphStyle, highlighted: Bool,
                           under appearance: NSAppearance) -> NSAttributedString {
        let text = NSMutableAttributedString(string: "\(entry.name)\t", attributes: [.font: nameFont])
        if let combination = entry.combination {
            let ink: NSColor = highlighted ? .selectedMenuItemTextColor
                : entry.isEnabled ? .labelColor : .disabledControlTextColor
            append(keycap(combination, ink: ink, lit: highlighted, under: appearance), to: text)
        }
        text.addAttribute(.paragraphStyle, value: column, range: NSRange(location: 0, length: text.length))
        return text
    }

    /// Where the combinations line up. The column is where a chip ends, so the entry that decides
    /// it has the longest name and combination together, not necessarily the longest name.
    static func columnStop(for groups: [Group]) -> CGFloat {
        let widest = groups.flatMap(\.entries).map { entry in
            let name = (entry.name as NSString).size(withAttributes: [.font: nameFont]).width
            return name + (entry.combination.map(chipWidth) ?? 0)
        }.max() ?? 0
        return widest + gap
    }

    static func chipWidth(for combination: String) -> CGFloat {
        ceil((combination as NSString).size(withAttributes: [.font: comboFont]).width) + keycapInset.width * 2
    }

    /// The space macOS leaves between a name and its key equivalent, which the chips stand in for.
    static let gap: CGFloat = 30

    private static let keycapInset = NSSize(width: 6, height: 2)

    /// The chip, a bitmap AppKit will not recolour, so it is given the ink the surrounding text
    /// will have. Its tile is the ink faded on a plain row and the highlight shaded darker on a lit
    /// one. The ink is resolved here, under the appearance the chip is for: drawing happens in a
    /// Core Animation commit, whose current appearance is not the control's.
    private static func keycap(_ text: String, ink: NSColor, lit: Bool = false,
                               under appearance: NSAppearance) -> NSImage {
        var ink = ink
        appearance.performAsCurrentDrawingAppearance { ink = ink.usingColorSpace(.sRGB) ?? ink }
        let tile = lit ? NSColor.black.withAlphaComponent(0.15) : ink.withAlphaComponent(0.18)
        let attributes: [NSAttributedString.Key: Any] = [.font: comboFont, .foregroundColor: ink]
        let inset = keycapInset
        let textSize = (text as NSString).size(withAttributes: attributes)
        let size = NSSize(width: chipWidth(for: text),
                          height: ceil(textSize.height) + inset.height * 2)
        return NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).setClip()
            tile.setFill()
            rect.fill()
            (text as NSString).draw(at: NSPoint(x: inset.width, y: inset.height), withAttributes: attributes)
            return true
        }
    }

    /// Centred on the capitals: an attachment lands on the baseline by default, which reads too
    /// low.
    private static func append(_ image: NSImage, to text: NSMutableAttributedString) {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = NSRect(x: 0, y: (nameFont.capHeight - image.size.height) / 2,
                                   width: image.size.width, height: image.size.height)
        text.append(NSAttributedString(attachment: attachment))
    }

    // MARK: The view

    /// The baseline of a plain title, whatever it carries: SwiftUI reads an AppKit control's
    /// baseline from its title, and a keycap would make a row sit lower.
    var body: some View {
        Control(picker: self)
            .alignmentGuide(.firstTextBaseline) { _ in Self.baseline }
    }

    private static let baseline: CGFloat = plain.firstBaselineOffsetFromTop

    /// How tall the control is: AppKit's frame is taller than the bezel, and `GestureRow` holds
    /// every row to it rather than to a number.
    static let height: CGFloat = plain.intrinsicContentSize.height

    private static let plain: LabelOnlyPopUp = {
        let button = LabelOnlyPopUp()
        button.prompt = "Aa"
        button.show("")
        return button
    }()

    private struct Control: NSViewRepresentable {
        let picker: ActionPicker

        /// Holds the current configuration: `makeNSView` runs once, so a closure capturing `groups`
        /// there would go stale.
        @MainActor final class Coordinator {
            var groups: [Group] = []
            var picked: (Pick) -> Void = { _ in }
            /// Last request answered, so a render that changed something else does not reopen.
            var openRequests = 0
        }

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> LabelOnlyPopUp {
            let button = LabelOnlyPopUp()
            let coordinator = context.coordinator
            button.entryFor = { id in coordinator.groups.flatMap(\.entries).first { $0.id == id } }
            button.onPick = { coordinator.picked($0) }

            update(button, context: context)
            return button
        }

        func updateNSView(_ nsView: LabelOnlyPopUp, context: Context) {
            update(nsView, context: context)
        }

        /// Rebuilds only what changed; the entries menu is rebuilt when the groups differ.
        private func update(_ button: LabelOnlyPopUp, context: Context) {
            let coordinator = context.coordinator
            coordinator.picked = picker.picked
            // Before anything draws: `show` reads both, and the groups branch below shows.
            button.isCapped = picker.maxWidth != nil
            button.prompt = picker.prompt
            button.isHidden = picker.isHidden
            button.listOverhang = picker.listOverhang

            if coordinator.groups != picker.groups {
                coordinator.groups = picker.groups
                // Built the same way every time, appearance changes included, so the two never
                // differ.
                let build = { [groups = picker.groups] in ActionPicker.entriesMenu(for: groups, under: $0) }
                button.buildEntries = build
                button.entries = build(button.effectiveAppearance)
                button.show(picker.selection)
            } else if button.shownID != picker.selection {
                button.show(picker.selection)
            }
            // The focus before the entries: the ring is on the control by the time its menu is up.
            if picker.takesFocusOnAppear { button.focusOnce() }
            if picker.opensOnAppear { button.openOnce() }
            if picker.openRequests != coordinator.openRequests {
                coordinator.openRequests = picker.openRequests
                button.open(pressedWith: picker.openedWith)
            }
        }

        /// A pop-up reports its widest item, never the one on show. Here the one item is the label,
        /// so that figure already carries the insets and chevron.
        func sizeThatFits(_ proposal: ProposedViewSize, nsView: LabelOnlyPopUp, context: Context) -> CGSize? {
            var size = nsView.intrinsicContentSize
            size.width = ActionPicker.width(hugging: size.width, cappedAt: picker.maxWidth)
            return size
        }
    }

    /// The control's width: what it wants, or the ceiling, whichever is less. Its own function so a
    /// test can read the rule without a `Context`.
    static func width(hugging wanted: CGFloat, cappedAt ceiling: CGFloat?) -> CGFloat {
        ceiling.map { min(wanted, $0) } ?? wanted
    }
}
