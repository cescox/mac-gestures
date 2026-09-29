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

    /// The layout answers for them with a private-use character that draws as a missing glyph.
    @Test func theFunctionKeysPastF12AreNamedToo() {
        #expect(KeyboardLayout.name(for: 105) == "F13")
        #expect(KeyboardLayout.name(for: 90) == "F20")
    }

    /// ß has no single capital, and *SS* would read as two keys pressed.
    @Test func aLetterWithNoSingleCapitalKeepsItsOwnShape() {
        #expect(KeyboardLayout.legend("a") == "A")
        #expect(KeyboardLayout.legend("ß") == "ß")
    }
}
