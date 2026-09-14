import Testing

/// Where a group of rows says macOS is using a gesture, as the rule rather than as the drawing.
/// Derived from what each row answered: one note at the head of a group the option takes whole, a
/// line on each row it takes in a group it does not.
@MainActor
@Suite struct SystemGestureNoteTests {
    private let lookUp = SystemGesture.taking { $0.fingers == 3 }
    private let pages = SystemGesture.taking({ _ in true }, key: "swipe", name: "Swipe between pages")

    /// Every row the same option's: one note above the group, since a line on each row would say
    /// one thing five times.
    @Test func oneOptionOnEveryRowIsSaidOnceAtTheHead() {
        let placement = SystemGestureNote.placement(owners: [lookUp, lookUp, lookUp])
        #expect(placement == .group(lookUp))
    }

    @Test func anOptionOnSomeRowsIsSaidOnThoseRows() {
        #expect(SystemGestureNote.placement(owners: [lookUp, nil, lookUp]) == .rows)
    }

    /// Two options across the rows stay on the rows: a note above the group can name only one.
    @Test func twoOptionsAcrossTheRowsAreSaidOnTheRows() {
        #expect(SystemGestureNote.placement(owners: [lookUp, pages]) == .rows)
    }

    @Test func noRowTakenSaysNothing() {
        #expect(SystemGestureNote.placement(owners: [nil, nil, nil]) == .none)
    }
}
