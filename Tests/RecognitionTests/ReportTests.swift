import Testing

import Recognition

/// What a report says as a whole: it lists every touch on its trackpad, so a touch it leaves out
/// has lifted, on that trackpad only and never in a silence.
@Suite struct ReportTests {
    /// A contact that waited for the phase instead would never settle, fire or leave the glass.
    ///
    /// Read once the dropout interval has closed: until then the touch coming back would reopen it.
    @Test func aTouchLeftOutOfAReportHasLifted() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        let landed = recogniser.strokes.contacts.map(\.id)
        _ = recogniser.read([down(2)], at: 0.050)
        _ = recogniser.read([down(2)], at: Instant(0.050) + Recogniser.dropoutInterval)

        #expect(recogniser.strokes.contacts.map(\.id) == [landed[1]])
    }

    @Test func aStrokeWhoseLastLiftIsStatedByOmissionSettles() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)

        #expect(recogniser.read([up(1)], at: 0.050).tapped.map(\.fingers) == [2])
    }

    /// Pooling trackpads would lift a resting hand every time the other trackpad was touched.
    @Test func aReportAboutOneTrackpadSaysNothingAboutATouchOnAnother() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 1)], at: 0)
        _ = recogniser.read([down(2, on: 2)], at: 0)
        _ = recogniser.read([down(1, on: 1)], at: 0.050)

        #expect(recogniser.strokes.contacts.count == 2)
        #expect(recogniser.strokes.contacts.allSatisfy { $0.lifted == nil })
    }

    /// Never synthesise a lift: three fingers given lifts at the gap's end would read as a clean
    /// three-finger tap, a false fire.
    ///
    /// Silence is not an omission: time passing names no trackpad.
    @Test func contactsLeftBehindByADeadStreamFireNothingEver() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2), down(3)], at: 0)

        #expect(recogniser.advance(to: 60).isEmpty)
        #expect(recogniser.deadline == nil)
    }
}
