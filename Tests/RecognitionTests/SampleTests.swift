import Testing

import Recognition

/// What a report says as a whole: it lists every touch on its trackpad, so a touch it leaves out
/// has lifted, on that trackpad only and never in a silence, which names none.
@Suite struct SampleTests {
    /// A contact that waited for the phase instead would never settle, fire or leave the glass.
    ///
    /// Read once the dropout interval has closed: until then the touch coming back would reopen it.
    @Test func aTouchLeftOutOfAReportHasLifted() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.050)
        _ = recogniser.read([down(2)], at: Instant(0.050) + Recogniser.dropoutInterval)

        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 2)])
    }

    @Test func aStrokeWhoseLastLiftIsStatedByOmissionSettles() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)

        #expect(recogniser.read([up(1)], at: 0.050).taps.map(\.fingers) == [2])
    }

    /// A report is about one trackpad: pooling would lift a resting hand whenever another pad was
    /// touched.
    @Test func aReportAboutOneTrackpadSaysNothingAboutATouchOnAnother() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 1)], at: 0)
        _ = recogniser.read([down(2, on: 2)], at: 0)
        _ = recogniser.read([down(1, on: 1)], at: 0.050)

        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 1), Touch(value: 2)])
    }

    /// Never synthesise a lift: lifts given to fingers left by a dead stream would read as a clean
    /// tap, the false fire that outranks every other failure.
    @Test func contactsLeftBehindByADeadStreamFireNothingEver() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2), down(3)], at: 0)

        #expect(recogniser.read([], at: 60).isEmpty)
        #expect(recogniser.nextRead == nil)
    }
}
