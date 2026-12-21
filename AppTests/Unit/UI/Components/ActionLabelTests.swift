import AppKit
import Foundation
import Testing

@MainActor
@Suite struct ActionLabelTests {
    /// Every kind, so a kind added later without a face fails here rather than reading as an empty
    /// row.
    @Test func everyKindOfActionHasAFace() throws {
        for action in try Self.oneOfEachKind() {
            let face = ActionIcon(of: action) != nil || ActionLabel.keycap(of: action) != nil
            #expect(face, "\(action.kind) has no face")
        }
    }

    @Test func aPresetIsItsNameAndKeysAndARecordingItsKeys() throws {
        let copy = Action.press(.keyCombination(try #require(KeyCombination("c", .command))))
        let unusual = Action.press(.keyCombination(try #require(KeyCombination("k", [.control, .option, .command]))))

        #expect(ActionLabel.name(of: copy) == "Copy")
        #expect(ActionLabel.keycap(of: copy) == "⌘C")
        #expect(ActionLabel.name(of: unusual) == nil)
        #expect(ActionLabel.keycap(of: unusual) == "⌃⌥⌘K")
    }

    @Test func aModifierIsItsNameAndItsGlyph() {
        #expect(ActionLabel.name(of: .press(.modifier(.rightOption))) == "Right Option")
        #expect(ActionLabel.keycap(of: .press(.modifier(.rightOption))) == "⌥")
        #expect(ActionLabel.keycap(of: .press(.modifier(.function))) == "fn")
    }

    /// A modifier's glyph is its name again, drawn.
    @Test func theKeysAreSpokenOnlyWhereTheyAreTheAction() throws {
        let copy = Action.press(.keyCombination(try #require(KeyCombination("c", .command))))

        #expect(ActionLabel.spoken(copy) == "Copy, ⌘C")
        #expect(ActionLabel.spoken(.press(.modifier(.rightOption))) == "Right Option")
    }

    @Test func anAddressIsNamedByItsSite() throws {
        let page = try #require(URL(string: "https://www.apple.com/macos/sequoia/"))
        let site = try #require(URL(string: "https://example.com"))

        #expect(ActionLabel.name(of: .launch(.webAddress(page))) == "apple.com/macos")
        #expect(ActionLabel.name(of: .launch(.webAddress(site))) == "example.com")
    }

    // MARK: What is no longer there

    /// The Finder can no longer be asked, and *Gone Away.app* reads as a file rather than the app.
    @Test func aMissingAppIsNamedWithoutItsExtension() {
        #expect(ActionLabel.name(of: Self.gone) == "Gone Away")
    }

    @Test func aMissingActionIsSpokenAsNotFound() {
        #expect(ActionLabel.spoken(Self.gone, shortcuts: nil) == "Gone Away, not found")
        #expect(ActionLabel.spoken(.launch(.shortcut(name: "Resize Image")), shortcuts: nil) == "Resize Image")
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

    private static let gone = Action.launch(.app(URL(fileURLWithPath: "/Applications/Gone Away.app")))

    private static func oneOfEachKind() throws -> [Action] {
        let actions: [Action] = [
            .press(.keyCombination(try #require(KeyCombination("c", .command)))),
            .press(.modifier(.rightOption)),
            .press(.mediaKey(.mute)),
            .middleClick,
            .launch(.shortcut(name: "Resize Image")),
            .launch(.app(URL(fileURLWithPath: "/System/Applications/Calendar.app"))),
            .launch(.webAddress(try #require(URL(string: "https://example.com")))),
        ]
        #expect(Set(actions.map(\.kind)) == Set(Action.Kind.allCases))
        return actions
    }
}
