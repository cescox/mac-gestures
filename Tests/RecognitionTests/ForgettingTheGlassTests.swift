import Testing

import Recognition

/// The touch numbers dropped: the glass keyed on them is forgotten unjudged, and a lift under a
/// number it never had opens nothing.
@Suite struct ForgettingTheGlassTests {
    /// No report will name the dropped numbers again, so the hand goes unjudged rather than read as
    /// the tap its disappearance would make.
    @Test func forgettingTheGlassDropsEveryStrokeWithoutJudgingOne() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.forgetTheGlass()

        #expect(recogniser.glass.isEmpty)
        #expect(recogniser.nextRead == nil)
        #expect(recogniser.read([], at: 1).isEmpty)
    }

    /// A lift under a number the glass never had carries no landing; read as a contact, it would
    /// land and lift at once and be a tap of every resting finger.
    @Test func aLiftOfATouchTheGlassNeverHadIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        let reissued = recogniser.read([up(1), up(2), up(3)], at: 0)
        let resting = recogniser.read([down(1), down(2), down(3)], at: 0.002)
        let later = recogniser.read([], at: 1)

        #expect((reissued + resting + later).taps.isEmpty)
        #expect(recogniser.glass.contacts.count == 3)
    }
}
