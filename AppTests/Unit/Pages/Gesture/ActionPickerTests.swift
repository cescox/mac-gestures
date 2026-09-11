import AppKit
import Testing

/// What the picker draws and builds, as the rules each must not break. The control that shows them
/// is driven in `LabelOnlyPopUpTests`. The first two are invisible on screen, and each first showed
/// up as some other bug.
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

    /// Setting a key equivalent to show ⌘C also binds it, firing the entry whenever ⌘C is pressed
    /// in the window.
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

    @Test func anEmptyListDrawsNoEntries() {
        let empty = ActionPicker.entriesMenu(for: [], under: Self.aqua)
        #expect(empty.items.isEmpty)
        #expect(ActionPicker.columnStop(for: []) == ActionPicker.gap)
    }

    /// AppKit greys the item and refuses the pick; the id stays so the entry in force can still be
    /// ticked.
    @Test func aDisabledEntryIsGreyedAndKeepsItsIdentity() throws {
        var shortcut = ActionPicker.Entry(id: "runShortcut", name: "Run Shortcut…", combination: nil)
        shortcut.isEnabled = false
        let menu = ActionPicker.entriesMenu(for: [ActionPicker.Group(header: nil, entries: [shortcut])],
                                            under: Self.aqua)
        let item = try #require(menu.items.first)

        #expect(item.isEnabled == false)
        #expect(item.representedObject as? String == "runShortcut")
        #expect(menu.items.count == 1)
    }

    /// AppKit greys the name it draws but leaves the chip, an image, at full strength.
    @Test func aDisabledEntryDimsItsKeycapWithItsName() {
        var copy = Self.groups[0].entries[0]
        let plain = ActionPicker.entryTitle(for: copy, column: .default, highlighted: false, under: Self.aqua)
        copy.isEnabled = false
        let greyed = ActionPicker.entryTitle(for: copy, column: .default, highlighted: false, under: Self.aqua)

        #expect(plain.keycapPixels() != greyed.keycapPixels())
    }

    @Test func aLitRowIsNotDrawnLikeAPlainOne() {
        let entry = Self.groups[0].entries[0]
        let column = NSParagraphStyle.default

        let plain = ActionPicker.entryTitle(for: entry, column: column, highlighted: false, under: Self.aqua)
        let lit = ActionPicker.entryTitle(for: entry, column: column, highlighted: true, under: Self.aqua)

        #expect(plain.string == lit.string)
        #expect(plain.keycapPixels() != lit.keycapPixels())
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
        guard let image = text.keycapImage else { return nil }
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

        #expect(light.keycapPixels(drawnUnder: Self.darkAqua) == light.keycapPixels(drawnUnder: Self.aqua))
        #expect(light.keycapPixels(drawnUnder: Self.aqua) != dark.keycapPixels(drawnUnder: Self.aqua))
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
}
