import Testing

@Suite struct ActionTests {
    /// A lone modifier is two events on the one key: down with its flag, up with none. Released
    /// with its flag still set, it reads to another process as a key that is still held.
    @Test(arguments: Action.ModifierKey.allCases)
    func aLoneModifierGoesDownWithItsFlagAndUpWithout(modifier: Action.ModifierKey) {
        #expect(modifier.keystrokes == [
            Keystroke(key: modifier.key, isDown: true, flags: modifier.flag),
            Keystroke(key: modifier.key, isDown: false, flags: []),
        ])
    }
}
