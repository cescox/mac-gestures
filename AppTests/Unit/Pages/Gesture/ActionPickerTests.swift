import AppKit
import Testing

/// The pop-up, as the rules it must not break rather than what it draws: traps invisible on screen,
/// and a keyboard rule invisible to anyone using a mouse.
@MainActor @Suite struct ActionPickerTests {
    private nonisolated static let groups = [
        ActionPicker.Group(header: "Editing", entries: [
            ActionPicker.Entry(id: "copy", name: "Copy", combination: "⌘C"),
            ActionPicker.Entry(id: "paste-text", name: "Paste as Text", combination: "⌥⇧⌘V"),
        ]),
        ActionPicker.Group(header: "Media", entries: [
            ActionPicker.Entry(id: "mute", name: "Mute", combination: nil),
        ]),
    ]

    private static let aqua = NSAppearance(named: .aqua)!
    private static let darkAqua = NSAppearance(named: .darkAqua)!

    /// An entry is found by `representedObject`, never `title`: once an item has an
    /// `attributedTitle`, AppKit synthesises `title` from the drawn string, so reading it finds
    /// nothing.
    @Test func everyEntryCarriesItsIdentityWhereItCanBeRead() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        let ids = menu.items.compactMap { $0.representedObject as? String }
        #expect(ids == ["copy", "paste-text", "mute"])
    }

    @Test func titleIsNotTheNameOnceAnEntryIsDrawn() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        let copy = menu.items.first { ($0.representedObject as? String) == "copy" }
        #expect(copy?.title != "Copy")
    }

    /// A key equivalent is a live shortcut, not a label: it would fire whenever ⌘C is pressed in
    /// the window.
    @Test func noEntryBindsTheCombinationItDisplays() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        #expect(menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
    }

    /// A heading is AppKit's own section header, not a disabled item dressed as one.
    @Test func headingsAreSectionHeaders() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        let headings = menu.items.filter(\.isSectionHeader)

        #expect(headings.map(\.title) == ["Editing", "Media"])
        #expect(headings.allSatisfy { $0.representedObject == nil })
    }

    @Test func aLineSeparatesEachGroupFromTheOneBefore() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)

        #expect(menu.items.filter(\.isSeparatorItem).count == Self.groups.count - 1)
        #expect(menu.items.first?.isSectionHeader == true)
    }

    @Test func aGroupWithNoHeadingDrawsItsLineAndNoHeading() {
        let menu = ActionPicker.entriesMenu(for: Self.groups + [
            ActionPicker.Group(header: nil, entries: [
                ActionPicker.Entry(id: "nothing", name: "Nothing", combination: nil),
            ]),
        ], under: Self.aqua)

        #expect(menu.items.filter(\.isSectionHeader).map(\.title) == ["Editing", "Media"])
        #expect(menu.items.filter(\.isSeparatorItem).count == 2)
        #expect(menu.items.last?.representedObject as? String == "nothing")
    }

    @Test func anEntryWithNoCombinationDrawsOnlyItsName() {
        let mute = Self.groups[1].entries[0]
        #expect(ActionPicker.label(for: mute, under: Self.aqua).string == "Mute")
    }

    @Test func anEntryWithACombinationDrawsOneKeycap() {
        let copy = Self.groups[0].entries[0]
        let label = ActionPicker.label(for: copy, under: Self.aqua)
        var keycaps = 0
        label.enumerateAttribute(.attachment, in: NSRange(location: 0, length: label.length)) { value, _, _ in
            if value != nil { keycaps += 1 }
        }
        #expect(keycaps == 1)
        #expect(label.string.hasPrefix("Copy"))
    }

    /// The column is where chips end, so each entry needs its name, the gap and its own chip inside
    /// it.
    @Test func everyChipClearsItsOwnNameByTheGap() {
        let font = NSFont.menuFont(ofSize: 0)
        let stop = ActionPicker.columnStop(for: Self.groups)

        for entry in Self.groups.flatMap(\.entries) {
            guard let combination = entry.combination else { continue }
            let name = (entry.name as NSString).size(withAttributes: [.font: font]).width
            #expect(stop - ActionPicker.chipWidth(for: combination) - name >= ActionPicker.gap)
        }
    }

    /// Space, Return and VoiceOver's press arrive at `performClick`, not `mouseDown`, and a pop-up
    /// answers them with its own one-item menu.
    @Test func keyboardActivationPresentsTheEntriesOnTheShownEntry() {
        let button = LabelOnlyPopUp(frame: .zero, pullsDown: false)
        let entries = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        button.entries = entries
        button.entryFor = { id in Self.groups.flatMap(\.entries).first { $0.id == id } }
        button.show("paste-text")

        var presented: (menu: NSMenu, anchor: NSMenuItem?)?
        button.present = { menu, anchor, _ in presented = (menu, anchor) }
        button.performClick(nil)

        #expect(presented?.menu === entries)
        #expect((presented?.anchor?.representedObject as? String) == "paste-text")
    }

    /// The arrow keys do not go through `performClick`: AppKit opens the button's own menu, whose
    /// one item is the label.
    @Test func theArrowKeysPresentTheEntriesRatherThanTheLabel() {
        let button = LabelOnlyPopUp(frame: .zero, pullsDown: false)
        let entries = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        button.entries = entries
        button.entryFor = { id in Self.groups.flatMap(\.entries).first { $0.id == id } }
        button.show("copy")

        var presented: NSMenu?
        button.present = { menu, _, _ in presented = menu }

        for arrow in [Self.downArrow, Self.upArrow] {
            presented = nil
            button.keyDown(with: arrow)
            #expect(presented === entries)
        }
    }

    /// VoiceOver performs `AXPress` and `AXShowMenu`, which AppKit answers from the cell without
    /// `performClick`, opening the one-item menu the label is drawn from.
    @Test func everyAccessibilityActionPresentsTheEntries() {
        let actions: [(String, (LabelOnlyPopUp) -> () -> Bool)] = [
            ("AXPress", { button in button.accessibilityPerformPress }),
            ("AXShowMenu", { button in button.accessibilityPerformShowMenu }),
        ]
        for (name, action) in actions {
            let button = Self.button()
            var presented: NSMenu?
            button.present = { menu, _, _ in presented = menu }

            #expect(action(button)() == true, "\(name) was not answered")
            #expect(presented === button.entries, "\(name) opened the wrong menu")
        }
    }

    /// The item holds a drawn string, so its title would be spoken with the keycap's attachment
    /// character. The words belong on the value alone: set on the button too, the name is said
    /// twice.
    @Test func theEntryOnShowIsSpokenAsWordsAndSaidOnce() {
        let button = Self.button()
        let item = button.menu?.items.first

        #expect(item?.title.contains("\u{fffc}") == true)
        #expect(item?.accessibilityLabel() == "Copy, ⌘C")
        #expect(button.accessibilityLabel() == nil)
    }

    /// A menu item is announced from its accessibility title and the button's value from its label.
    /// With only the label set, VoiceOver read the drawn title, keycap attachment and all.
    @Test func everyEntryIsAnnouncedWithItsCombination() {
        let menu = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        let copy = menu.items.first { ($0.representedObject as? String) == "copy" }

        #expect(copy?.accessibilityTitle() == "Copy, ⌘C")
        #expect(copy?.accessibilityLabel() == "Copy, ⌘C")
    }

    /// The keycap is an image, so the combination is said after the name rather than left to the
    /// drawing.
    @Test func anEntryIsSpokenAsItsNameThenItsCombination() {
        #expect(Self.groups[0].entries[0].spoken == "Copy, ⌘C")
        #expect(Self.groups[1].entries[0].spoken == "Mute")
    }

    /// This pop-up pops a menu it does not own, so nothing draws it pressed for it: it must be
    /// highlighted throughout tracking, as a stock pop-up is.
    @Test func theButtonDrawsPressedWhileTheEntriesAreUp() {
        let button = Self.button()
        var whileOpen: Bool?
        button.present = { _, _, _ in whileOpen = button.isHighlighted }

        button.performClick(nil)

        #expect(whileOpen == true)
        #expect(button.isHighlighted == false)
    }

    /// A menu built fresh for a different selection must not keep the old tick.
    @Test func onlyTheEntryOnShowIsTicked() {
        let button = Self.button()
        button.show("mute")

        let ticked = button.entries?.items.filter { $0.state == .on }
        #expect(ticked?.compactMap { $0.representedObject as? String } == ["mute"])
    }

    /// A keycap is a bitmap that keeps the colours it was drawn with while macOS turns a
    /// highlighted row's text white, so both the row left and the row entered are drawn again.
    @Test func theKeycapFollowsTheRowThePointerIsOn() {
        let button = Self.button()
        let entries = try! #require(button.entries)
        let copy = try! #require(entries.items.first { ($0.representedObject as? String) == "copy" })
        let paste = try! #require(entries.items.first { ($0.representedObject as? String) == "paste-text" })

        button.menu(entries, willHighlight: copy)
        #expect(button.highlightedID == "copy")

        button.menu(entries, willHighlight: paste)
        #expect(button.highlightedID == "paste-text")

        button.menu(entries, willHighlight: nil)
        #expect(button.highlightedID == nil)
    }

    /// A caller assembles its list at runtime, so an empty list or an unknown selection draws
    /// nothing and must not crash.
    @Test func anEmptyListAndAnUnknownSelectionDrawNothing() {
        let empty = ActionPicker.entriesMenu(for: [], under: Self.aqua)
        #expect(empty.items.isEmpty)
        #expect(ActionPicker.columnStop(for: []) == ActionPicker.gap)

        let button = Self.button()
        button.show("no-such-entry")

        #expect(button.shownID == "no-such-entry")
        #expect(button.menu?.items.first?.attributedTitle?.length == 0)
        #expect(button.menu?.items.first?.accessibilityLabel() == nil)
        #expect(button.entries?.items.allSatisfy { $0.state == .off } == true)
    }

    /// A detail control appears with nothing chosen in it yet, so no selection draws and speaks the
    /// prompt.
    @Test func aSelectionNoEntryCarriesDrawsThePrompt() {
        let button = Self.button()
        button.prompt = "Add Action"
        button.show("")

        #expect(button.menu?.items.first?.attributedTitle?.string == "Add Action")
        #expect(button.menu?.items.first?.accessibilityLabel() == "Add Action")
    }

    @Test func anEntryOnShowOutranksThePrompt() {
        let button = Self.button()
        button.prompt = "Add Action"
        button.show("mute")

        #expect(button.menu?.items.first?.attributedTitle?.string == "Mute")
    }

    /// Asked to open, it opens once however often it is asked: it is asked on every render, and a
    /// menu that reopened each time could never be dismissed. With no window yet it does nothing.
    /// Asynchronous because the opening waits for the main queue; yielding lets it run.
    @Test func aPickerAskedToOpenItselfDoesSoOnceAndOnlyInAWindow() async throws {
        let button = Self.button()
        var opened = 0
        button.present = { _, _, _ in opened += 1 }

        button.openOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 0, "opened with no window to open in")

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)

        button.openOnce()
        button.openOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 1)
    }

    /// AppKit greys the title it draws but not the keycap, an image inside it, so the keycap has to
    /// dim with the name.
    @Test func aDisabledControlDimsItsKeycapWithItsName() {
        let button = Self.button()
        let full = Self.keycap(in: try! #require(button.menu?.items.first?.attributedTitle))

        button.isEnabled = false

        #expect(Self.keycap(in: try! #require(button.menu?.items.first?.attributedTitle)) != full)
    }

    /// The menu is built in more than one place, so every entry is wired where it is set. That also
    /// keeps the button out of the closures it stores.
    @Test func everyEntryIsWiredWhenTheMenuIsHandedOver() {
        let button = Self.button()
        let entries = try! #require(button.entries)
        let choosable = entries.items.filter { $0.representedObject is String }

        #expect(choosable.count == 3)
        #expect(choosable.allSatisfy { $0.target as? LabelOnlyPopUp === button })
        #expect(choosable.allSatisfy { $0.action == #selector(LabelOnlyPopUp.picked(_:)) })
    }

    /// Before macOS 26.4 the delegate is not told the highlight has gone for the topmost open menu,
    /// and this menu always is: the last row the pointer was on keeps the keycap drawn for a blue
    /// background.
    @Test func closingTheMenuLeavesNoRowDrawnLit() {
        let button = Self.button()
        let entries = try! #require(button.entries)
        let copy = try! #require(entries.items.first { ($0.representedObject as? String) == "copy" })
        let plain = Self.keycap(in: try! #require(copy.attributedTitle))

        button.menu(entries, willHighlight: copy)
        button.menuDidClose(entries)

        #expect(button.highlightedID == nil)
        #expect(Self.keycap(in: try! #require(copy.attributedTitle)) == plain)
    }

    @Test func aLitRowIsNotDrawnLikeAPlainOne() {
        let entry = Self.groups[0].entries[0]
        let column = NSParagraphStyle.default

        let plain = ActionPicker.entryTitle(for: entry, column: column, highlighted: false, under: Self.aqua)
        let lit = ActionPicker.entryTitle(for: entry, column: column, highlighted: true, under: Self.aqua)

        #expect(plain.string == lit.string)
        #expect(Self.keycap(in: plain) != Self.keycap(in: lit))
    }

    /// On the lit row the ink is white, so the chip's tile has to darken the highlight: a lighter
    /// tile would nearly meet the glyph.
    @Test func theLitChipDarkensTheHighlightUnderIt() {
        let entry = Self.groups[0].entries[0]
        let lit = ActionPicker.entryTitle(for: entry, column: .default, highlighted: true, under: Self.aqua)
        let highlight = NSColor.systemBlue

        let tile = try! #require(Self.tile(of: lit, over: highlight))

        #expect(Self.lightness(of: tile) < Self.lightness(of: highlight))
    }

    private static func tile(of text: NSAttributedString, over ground: NSColor) -> NSColor? {
        guard let image = image(in: text) else { return nil }
        let pixels = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(image.size.width), pixelsHigh: Int(image.size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
        aqua.performAsCurrentDrawingAppearance {
            ground.setFill()
            NSRect(origin: .zero, size: image.size).fill()
            image.draw(in: NSRect(origin: .zero, size: image.size))
        }
        NSGraphicsContext.restoreGraphicsState()
        return pixels.colorAt(x: 2, y: pixels.pixelsHigh / 2)
    }

    private static func lightness(of colour: NSColor) -> CGFloat {
        colour.usingColorSpace(.deviceGray)!.whiteComponent
    }

    /// A keycap's colours are fixed when it is built: the title is drawn inside a Core Animation
    /// commit, where the current appearance may be stale, so the appearance is an input to the
    /// label.
    @Test func aKeycapIsColouredForTheAppearanceItWasBuiltUnder() {
        let entry = Self.groups[0].entries[0]

        let light = ActionPicker.label(for: entry, under: Self.aqua)
        let dark = ActionPicker.label(for: entry, under: Self.darkAqua)

        #expect(Self.keycap(in: light, drawnUnder: Self.darkAqua) == Self.keycap(in: light, drawnUnder: Self.aqua))
        #expect(Self.keycap(in: light, drawnUnder: Self.aqua) != Self.keycap(in: dark, drawnUnder: Self.aqua))
    }

    /// The keycap's pixels, so a test can say two drawings differ without looking at them.
    private static func keycap(in text: NSAttributedString) -> Data? {
        keycap(in: text, drawnUnder: aqua)
    }

    /// The same, under a chosen appearance: the one AppKit would use is not under a test's control.
    private static func keycap(in text: NSAttributedString, drawnUnder appearance: NSAppearance) -> Data? {
        guard let image = image(in: text) else { return nil }
        let pixels = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(image.size.width), pixelsHigh: Int(image.size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: pixels)
        appearance.performAsCurrentDrawingAppearance {
            image.draw(in: NSRect(origin: .zero, size: image.size))
        }
        NSGraphicsContext.restoreGraphicsState()
        return pixels.tiffRepresentation
    }

    private static func image(in text: NSAttributedString) -> NSImage? {
        var image: NSImage?
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let attachment = value as? NSTextAttachment { image = attachment.image }
        }
        return image
    }

    /// A name the product does not choose needs a ceiling: a long Shortcut name would squeeze the
    /// picker beside it.
    @Test func aCeilingStopsTheControlAndNothingElseDoes() {
        #expect(ActionPicker.width(hugging: 400, cappedAt: 180) == 180)
        #expect(ActionPicker.width(hugging: 90, cappedAt: 180) == 90)
        #expect(ActionPicker.width(hugging: 400, cappedAt: nil) == 400)
    }

    /// AppKit draws an ellipsis only when told to truncate; a label with no ceiling is never
    /// narrower than itself.
    @Test func onlyACappedLabelIsDrawnToTruncate() {
        let entry = Self.groups[0].entries[0]

        #expect(Self.truncation(in: ActionPicker.label(for: entry, capped: true, under: Self.aqua)) == .byTruncatingTail)
        #expect(Self.truncation(in: ActionPicker.label(for: entry, capped: false, under: Self.aqua)) == nil)
    }

    private static func truncation(in text: NSAttributedString) -> NSLineBreakMode? {
        var mode: NSLineBreakMode?
        text.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let style = value as? NSParagraphStyle { mode = style.lineBreakMode }
        }
        return mode
    }

    /// AppKit keeps a pop-up's own menu at least as wide as its button; this one is popped by hand,
    /// so it has to say so.
    @Test func theEntriesAreNeverNarrowerThanTheButton() {
        let button = Self.button()
        button.setFrameSize(NSSize(width: 220, height: 24))
        button.present = { _, _, _ in }

        button.performClick(nil)

        #expect(button.entries?.minimumWidth == 220)
    }

    /// A keycap is a bitmap, so the entries are rebuilt when the appearance changes, and a fresh
    /// menu has nothing ticked.
    @Test func theTickSurvivesTheRebuildAnAppearanceChangeCauses() {
        let button = Self.button()
        button.buildEntries = { ActionPicker.entriesMenu(for: Self.groups, under: $0) }
        button.show("mute")

        button.viewDidChangeEffectiveAppearance()

        let ticked = button.entries?.items.filter { $0.state == .on }
        #expect(ticked?.compactMap { $0.representedObject as? String } == ["mute"])
    }

    private static func button() -> LabelOnlyPopUp {
        let button = LabelOnlyPopUp(frame: .zero, pullsDown: false)
        let label = NSMenu()
        label.addItem(NSMenuItem(title: "", action: nil, keyEquivalent: ""))
        button.menu = label
        button.entries = ActionPicker.entriesMenu(for: groups, under: aqua)
        button.entryFor = { id in groups.flatMap(\.entries).first { $0.id == id } }
        button.show("copy")
        return button
    }

    private static let downArrow = arrow(NSDownArrowFunctionKey, code: 125)
    private static let upArrow = arrow(NSUpArrowFunctionKey, code: 126)

    private static func arrow(_ character: Int, code: UInt16) -> NSEvent {
        let characters = String(UnicodeScalar(character)!)
        return NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                windowNumber: 0, context: nil, characters: characters,
                                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)!
    }
}
