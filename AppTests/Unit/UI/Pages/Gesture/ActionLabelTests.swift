import AppKit
import Foundation
import Testing

@MainActor
@Suite struct ActionLabelTests {
    /// Every kind, so a kind added later without a face fails here rather than reading as an empty
    /// row.
    @Test func everyKindOfActionHasAFace() throws {
        for action in try Self.oneOfEachKind() {
            let face = ActionLabel.icon(of: action) != nil || ActionLabel.keycap(of: action) != nil
            #expect(face, "\(action.kind) has no face")
        }
    }

    @Test func aPresetIsItsNameAndKeysAndARecordingItsKeys() throws {
        let copy = Action.keyCombination(try #require(KeyCombination("c", .command)))
        let unusual = Action.keyCombination(try #require(KeyCombination("k", [.control, .option, .command])))

        #expect(ActionLabel.name(of: copy) == "Copy")
        #expect(ActionLabel.keycap(of: copy) == "⌘C")
        #expect(ActionLabel.name(of: unusual) == nil)
        #expect(ActionLabel.keycap(of: unusual) == "⌃⌥⌘K")
    }

    @Test func aModifierIsItsNameAndItsGlyph() {
        #expect(ActionLabel.name(of: .modifier(.rightOption)) == "Right Option")
        #expect(ActionLabel.keycap(of: .modifier(.rightOption)) == "⌥")
        #expect(ActionLabel.keycap(of: .modifier(.function)) == "fn")
    }

    /// A modifier's glyph is its name again, drawn.
    @Test func theKeysAreSpokenOnlyWhereTheyAreTheAction() throws {
        let copy = Action.keyCombination(try #require(KeyCombination("c", .command)))

        #expect(ActionLabel.spoken(copy) == "Copy, ⌘C")
        #expect(ActionLabel.spoken(.modifier(.rightOption)) == "Right Option")
    }

    @Test func anAddressIsNamedByItsSite() throws {
        let page = try #require(URL(string: "https://www.apple.com/macos/sequoia/"))
        let site = try #require(URL(string: "https://example.com"))

        #expect(ActionLabel.name(of: .openURL(page)) == "apple.com/macos")
        #expect(ActionLabel.name(of: .openURL(site)) == "example.com")
    }

    // MARK: What is no longer there

    /// Missing is known, never guessed: no Shortcut is called missing while the library is being
    /// read or could not be read.
    @Test func anActionIsMissingOnlyWhereThatIsKnown() {
        let resize = Action.runShortcut(name: "Resize Image")

        #expect(ActionLabel.isMissing(Self.gone, shortcuts: nil))
        #expect(!ActionLabel.isMissing(.openApp(URL(fileURLWithPath: "/System/Applications/Calendar.app")), shortcuts: nil))
        #expect(!ActionLabel.isMissing(resize, shortcuts: nil))
        #expect(!ActionLabel.isMissing(resize, shortcuts: ["Resize Image"]))
        #expect(ActionLabel.isMissing(resize, shortcuts: ["Crop"]))
        #expect(ActionLabel.isMissing(resize, shortcuts: []))
    }

    /// The Finder can no longer be asked, and *Gone Away.app* reads as a file rather than the app.
    @Test func aMissingAppIsNamedWithoutItsExtension() {
        #expect(ActionLabel.name(of: Self.gone) == "Gone Away")
    }

    @Test func aMissingActionIsSpokenAsNotFound() {
        #expect(ActionLabel.spoken(Self.gone, shortcuts: nil) == "Gone Away, not found")
        #expect(ActionLabel.spoken(.runShortcut(name: "Resize Image"), shortcuts: nil) == "Resize Image")
    }

    /// Exactly the width given, so the row can hug it: a wider frame centred the name and left a
    /// gap beside the face.
    @Test func aLongNameIsCutInTheMiddleToFitAndShortOnesAreLeftAlone() {
        let font = NSFont.preferredFont(forTextStyle: .body)
        func width(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width }
        let long = "A Shortcut That Was Deleted From The Library Long Ago"

        let cut = ActionLabel.shortened(long, toFit: 220)
        #expect(cut.contains("…") && cut.hasPrefix("A Short") && cut.hasSuffix("Long Ago"))
        #expect(width(cut) <= 220 && width(cut) > 200, "cut to the width, not far short of it")
        #expect(ActionLabel.shortened("Calendar", toFit: 220) == "Calendar")
    }

    /// In its own colours: a template would be drawn in the text's ink and lose the yellow.
    @Test func theWarningIsDrawnInItsOwnColours() throws {
        let image = try #require(ActionLabel.Icon.warning.image(size: 16, ink: .labelColor))
        let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        var yellow = false
        for x in 0..<bitmap.pixelsWide { for y in 0..<bitmap.pixelsHigh {
            if let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.5,
               c.redComponent > 0.7, c.greenComponent > 0.5, c.blueComponent < 0.4 { yellow = true }
        } }
        #expect(yellow)
    }

    private static let gone = Action.openApp(URL(fileURLWithPath: "/Applications/Gone Away.app"))

    private static func oneOfEachKind() throws -> [Action] {
        let actions: [Action] = [
            .keyCombination(try #require(KeyCombination("c", .command))),
            .modifier(.rightOption),
            .mediaKey(.mute),
            .middleClick,
            .runShortcut(name: "Resize Image"),
            .openApp(URL(fileURLWithPath: "/System/Applications/Calendar.app")),
            .openURL(try #require(URL(string: "https://example.com"))),
        ]
        #expect(Set(actions.map(\.kind)) == Set(Action.Kind.allCases))
        return actions
    }
}
