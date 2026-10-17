/// How a control a pick put in a gesture's sheet holds the keyboard. Taken once, on landing in a
/// window: a render happens whenever anything changes, so retaking would pull it back. A control
/// the pointer focused gives it back once answered, since a click leaves no ring; the keyboard's
/// keeps it.
struct KeyboardFocus {
    var asked: PointerOrKeyboard?

    var arrivedWith: PointerOrKeyboard?

    private var isTaken = false

    /// Answers once.
    mutating func take() -> PointerOrKeyboard? {
        guard let asked, !isTaken else { return nil }
        isTaken = true
        arrivedWith = asked
        return asked
    }

    var givesTheKeyboardBack: Bool { arrivedWith == .pointer }
}
