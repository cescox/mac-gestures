import Testing

@MainActor
@Suite struct ActionParameterTests {
    @Test func aModifierKeyIsListedWithItsGlyph() throws {
        let keys = ActionParameter.modifierKeys
        let rightOption = try #require(keys.first { $0.id == KeyOrButton.ModifierKey.rightOption.rawValue })
        let function = try #require(keys.first { $0.id == KeyOrButton.ModifierKey.function.rawValue })

        #expect(keys.count == KeyOrButton.ModifierKey.allCases.count)
        #expect(rightOption.name == "Right Option")
        #expect(rightOption.keycap == ActionLabel.keycap(of: .press(.modifier(.rightOption))))
        #expect(function.keycap == "fn")
    }

    /// The library is read after the sheet appears; with nothing to match, the pop-up showed its
    /// prompt over a gesture that had a Shortcut all along.
    @Test func theChosenShortcutIsListedWhileTheLibraryIsRead() {
        #expect(ActionParameter.shortcuts(library: nil, chosen: "Resize Image") == ["Resize Image"])
        #expect(ActionParameter.shortcuts(library: nil, chosen: nil) == [])
    }

    /// It is still what the gesture runs until something else is chosen.
    @Test func aShortcutGoneFromTheLibraryStaysListed() {
        #expect(ActionParameter.shortcuts(library: ["Crop"], chosen: "Resize Image") == ["Crop", "Resize Image"])
        #expect(ActionParameter.shortcuts(library: ["Resize Image", "Crop"], chosen: "Resize Image") == ["Resize Image", "Crop"])
    }

    @Test func aMissingShortcutIsListedAsGoneAndUnpickable() throws {
        let entries = ActionParameter.shortcutEntries(library: ["Crop"], chosen: "Resize Image")
        let crop = try #require(entries.first { $0.id == "Crop" })
        let gone = try #require(entries.first { $0.id == "Resize Image" })

        #expect(crop.isEnabled && crop.icon == nil)
        #expect(!gone.isEnabled && gone.icon == .warning)
    }

    @Test func aShortcutIsNotCalledGoneWhileTheLibraryIsUnknown() throws {
        let unread = try #require(ActionParameter.shortcutEntries(library: nil, chosen: "Resize Image").first)
        let held = try #require(ActionParameter.shortcutEntries(library: ["Resize Image"], chosen: "Resize Image").first)

        #expect(unread.isEnabled && unread.icon == nil)
        #expect(held.isEnabled && held.icon == nil)
    }

    /// Its glyph is the name again, drawn; VoiceOver reading both says the key twice.
    @Test func aModifierKeyIsSpokenByItsNameAlone() throws {
        let rightOption = try #require(ActionParameter.modifierKeys.first { $0.id == KeyOrButton.ModifierKey.rightOption.rawValue })
        #expect(rightOption.spoken == "Right Option")
    }
}
