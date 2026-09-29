import AppKit
import Testing

@MainActor @Suite struct EntryTitlesTests {
    @Test func anEntryWithNoCombinationDrawsOnlyItsName() {
        let mute = PickerFixture.groups[1].entries[0]
        #expect(mute.label(under: PickerFixture.aqua).string == "Mute")
    }

    @Test func anEntryWithACombinationDrawsOneKeycap() {
        let copy = PickerFixture.groups[0].entries[0]
        let label = copy.label(under: PickerFixture.aqua)
        var keycaps = 0
        label.enumerateAttribute(.attachment, in: NSRange(location: 0, length: label.length)) { value, _, _ in
            if let image = (value as? NSTextAttachment)?.image, image.size.height > 1 { keycaps += 1 }
        }
        #expect(keycaps == 1)
        #expect(label.string.hasPrefix("Copy"))
    }

    /// The column is where keycaps end, so an entry needs its name, the gap and its own keycap
    /// inside it: the widest name carrying a long combination is the one that collides.
    @Test func everyKeycapClearsItsOwnNameByTheGap() {
        let font = NSFont.menuFont(ofSize: 0)
        let stop = ActionPicker.Entry.columnStop(for: PickerFixture.groups)

        for entry in PickerFixture.groups.flatMap(\.entries) {
            guard let keycap = entry.keycap else { continue }
            let name = (entry.name as NSString).size(withAttributes: [.font: font]).width
            #expect(stop - Keycap.width(for: keycap) - name >= ActionPicker.Entry.gap)
        }
    }

    /// AppKit greys the name it draws and leaves the keycap, an image, at full strength.
    @Test func aDisabledEntryDimsItsKeycapWithItsName() {
        var copy = PickerFixture.groups[0].entries[0]
        let plain = copy.menuTitle(column: .default, highlighted: false, under: PickerFixture.aqua)
        copy.isEnabled = false
        let greyed = copy.menuTitle(column: .default, highlighted: false, under: PickerFixture.aqua)

        #expect(plain.keycapPixels() != greyed.keycapPixels())
    }

    @Test func aLitRowIsNotDrawnLikeAPlainOne() {
        let entry = PickerFixture.groups[0].entries[0]
        let column = NSParagraphStyle.default

        let plain = entry.menuTitle(column: column, highlighted: false, under: PickerFixture.aqua)
        let lit = entry.menuTitle(column: column, highlighted: true, under: PickerFixture.aqua)

        #expect(plain.string == lit.string)
        #expect(plain.keycapPixels() != lit.keycapPixels())
    }

    /// The ink on a lit row is white, and a tile of faded ink lifts a mid-blue ground toward the
    /// glyph until the two nearly meet.
    @Test func theLitKeycapDarkensTheHighlightUnderIt() {
        let entry = PickerFixture.groups[0].entries[0]
        let lit = entry.menuTitle(column: .default, highlighted: true, under: PickerFixture.aqua)
        let highlight = NSColor.systemBlue

        let tile = try! #require(Self.tile(of: lit, over: highlight))

        #expect(Self.lightness(of: tile) < Self.lightness(of: highlight))
    }

    private static func tile(of text: NSAttributedString, over ground: NSColor) -> NSColor? {
        guard let pixels = text.keycapBitmap(over: ground) else { return nil }
        return pixels.colorAt(x: 2, y: pixels.pixelsHigh / 2)
    }

    private static func lightness(of colour: NSColor) -> CGFloat {
        colour.usingColorSpace(.deviceGray)!.whiteComponent
    }

    /// The title is drawn inside a Core Animation commit, where the drawing appearance is whatever
    /// the thread last had: after a switch to light it can still be dark, and a keycap resolving
    /// its ink there comes out white on white.
    @Test func aKeycapIsColouredForTheAppearanceItWasBuiltUnder() {
        let entry = PickerFixture.groups[0].entries[0]

        let light = entry.label(under: PickerFixture.aqua)
        let dark = entry.label(under: Self.darkAqua)

        #expect(light.keycapPixels(drawnUnder: Self.darkAqua) == light.keycapPixels(drawnUnder: PickerFixture.aqua))
        #expect(light.keycapPixels(drawnUnder: PickerFixture.aqua) != dark.keycapPixels(drawnUnder: PickerFixture.aqua))
    }

    /// AppKit draws an ellipsis only when told to truncate; a label with no ceiling is never
    /// narrower than itself.
    @Test func onlyACappedLabelIsDrawnToTruncate() {
        let entry = PickerFixture.groups[0].entries[0]

        #expect(Self.truncation(in: entry.label(capped: true, under: PickerFixture.aqua)) == .byTruncatingMiddle)
        #expect(Self.truncation(in: entry.label(capped: false, under: PickerFixture.aqua)) == nil)
    }

    /// The paragraph's rule is its first character's, so a label led by an icon or a keycap image
    /// has to carry the truncation on that too.
    @Test func aCappedLabelLedByAnIconIsCutInTheMiddleFromItsFirstCharacter() {
        var entry = ActionPicker.Entry(id: "gone", name: "A Very Long Name", keycap: nil)
        entry.icon = .warning
        let label = entry.label(capped: true, under: PickerFixture.aqua)

        let first = label.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        #expect(first?.lineBreakMode == .byTruncatingMiddle)
    }

    private static func truncation(in text: NSAttributedString) -> NSLineBreakMode? {
        var mode: NSLineBreakMode?
        text.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let style = value as? NSParagraphStyle { mode = style.lineBreakMode }
        }
        return mode
    }

    private static let darkAqua = NSAppearance(named: .darkAqua)!
}
