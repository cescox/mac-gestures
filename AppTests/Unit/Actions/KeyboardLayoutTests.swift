import Testing

/// What this keyboard types, both ways round. Nothing here names a keycode, so it passes on any
/// layout.
@MainActor
@Suite struct KeyboardLayoutTests {
    @Test(arguments: ["c", "x", "v", "z", "w", "t", "q", "f", "5"])
    func everyCharacterThePresetsUseHasAKey(character: String) {
        #expect(KeyboardLayout.key(for: character) != nil)
    }

    @Test func aCharacterAndItsKeyNameEachOther() throws {
        let key = try #require(KeyboardLayout.key(for: "c"))
        #expect(KeyboardLayout.name(for: key) == "C")
    }

    /// Space types a space, which as a keycap is a gap nobody can see.
    @Test func aKeyWithASymbolIsNamedBySymbolRatherThanByWhatItTypes() {
        #expect(KeyboardLayout.name(for: 49) == "␣")
        #expect(KeyboardLayout.name(for: 53) == "⎋")
    }

    @Test func aKeyThatTypesNothingHasNoName() {
        #expect(KeyboardLayout.name(for: 200) == nil)
    }

    @Test func theAnswerIsTheSameOnASecondAsk() {
        #expect(KeyboardLayout.key(for: "c") == KeyboardLayout.key(for: "c"))
        #expect(KeyboardLayout.name(for: 0) == KeyboardLayout.name(for: 0))
    }
}
