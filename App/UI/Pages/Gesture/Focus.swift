/// What a pick was made with. The keyboard picks from a control it has the focus on; a click
/// never gives a pop-up the focus, so being first responder is the whole test.
enum Input {
    case pointer, keyboard
}

/// How a control a pick put on the row holds the keyboard: whether it was asked to, whether it
/// has, and what the focus arrived with. Taken once, on landing in a window: a render happens on
/// any change and would pull the keyboard back. A pointer pick gives it back once answered; a
/// keyboard pick keeps it, so Tab moves on.
struct Focus {
    var asked: Input?

    var arrivedWith: Input?

    private var isTaken = false

    /// Answers once.
    mutating func take() -> Input? {
        guard let asked, !isTaken else { return nil }
        isTaken = true
        arrivedWith = asked
        return asked
    }

    var givesTheKeyboardBack: Bool { arrivedWith == .pointer }
}
