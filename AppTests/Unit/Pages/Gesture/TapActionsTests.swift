import CoreGraphics
import Testing

/// The list's rule: which rows it shows and what it says beside them, pinned as a rule rather than
/// as the drawing.
@MainActor
@Suite struct TapActionsTests {
    // MARK: - Where the rows say macOS is using a gesture

    private let lookUp = SystemGesture.taking { $0.fingers == 3 }
    private let pages = SystemGesture.taking({ _ in true }, key: "swipe", name: "Swipe between pages")

    /// Every row the same option's: one note above the group, since a line on each row would say
    /// one thing five times.
    @Test func oneOptionOnEveryRowIsSaidOnceAtTheHead() {
        let placement = TapActions.placement(owners: [lookUp, lookUp, lookUp], isMultiTapOn: true)
        #expect(placement.note == .group(lookUp))
    }

    @Test func anOptionOnSomeRowsIsSaidOnThoseRows() {
        let placement = TapActions.placement(owners: [lookUp, nil, lookUp], isMultiTapOn: true)
        #expect(placement.note == .rows)
    }

    /// Two options across the rows stay on the rows: a note above the group can name only one.
    @Test func twoOptionsAcrossTheRowsAreSaidOnTheRows() {
        let placement = TapActions.placement(owners: [lookUp, pages], isMultiTapOn: true)
        #expect(placement.note == .rows)
    }

    @Test func noRowTakenSaysNothing() {
        let placement = TapActions.placement(owners: [nil, nil, nil], isMultiTapOn: true)
        #expect(placement == TapActions.Placement(shown: 3, note: .none, hasFooter: false))
    }

    // MARK: - Which rows the switch leaves

    @Test func theSingleTapAloneIsShownWhileMultipleTapsAreOff() {
        let placement = TapActions.placement(owners: [nil, nil, nil], isMultiTapOn: false)
        #expect(placement == TapActions.Placement(shown: 1, note: .none, hasFooter: true))
    }

    /// The note above the rows already explains the state, so there is no footer.
    @Test func theNoteAboveTheRowsWinsOverTheSwitch() {
        let placement = TapActions.placement(owners: [lookUp, lookUp, lookUp], isMultiTapOn: false)
        #expect(placement == TapActions.Placement(shown: 1, note: .group(lookUp), hasFooter: false))
    }

    /// Hidden rows place nothing: macOS having only those leaves the single tap unmarked, and the
    /// footer says why the others are missing.
    @Test func aRowThatIsNotShownPlacesNoNote() {
        let placement = TapActions.placement(owners: [nil, lookUp, lookUp], isMultiTapOn: false)
        #expect(placement == TapActions.Placement(shown: 1, note: .none, hasFooter: true))
    }

    /// The hidden rows are the app's, so the footer stays: turning the switch on would bring them
    /// back live. Only every tap of the finger count taken puts the note above the rows.
    @Test func theSingleTapAloneTakenKeepsTheFooter() {
        let placement = TapActions.placement(owners: [lookUp, nil, nil], isMultiTapOn: false)
        #expect(placement == TapActions.Placement(shown: 1, note: .rows, hasFooter: true))
    }
}
