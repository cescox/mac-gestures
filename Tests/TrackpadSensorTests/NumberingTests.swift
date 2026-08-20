import Foundation
import Testing

@testable import TrackpadSensor

@Suite struct NumberingTests {
    // MARK: - A number, and who keeps it

    @Test func theSameObjectKeepsItsNumber() {
        var numbering = Numbering()
        let contact = StreamObject(1)

        #expect(numbering.number(for: contact) == numbering.number(for: contact))
    }

    @Test func aFreshObjectForTheSameContactKeepsItsNumber() {
        var numbering = Numbering()

        let first = numbering.number(for: StreamObject(1))
        let second = numbering.number(for: StreamObject(1))

        #expect(first == second)
    }

    @Test func twoContactsGetDifferentNumbers() {
        var numbering = Numbering()

        #expect(numbering.number(for: StreamObject(1)) != numbering.number(for: StreamObject(2)))
    }

    // MARK: - Forgetting

    @Test func aContactThatLandsAgainAfterBeingForgottenReadsAsNew() {
        var numbering = Numbering()
        let contact = StreamObject(1)

        let landed = numbering.number(for: contact)
        numbering.forget(contact)

        #expect(numbering.number(for: contact) != landed)
    }

    @Test func forgettingEveryContactEmptiesTheRegister() {
        var numbering = Numbering()
        let contacts = (1...3).map(StreamObject.init)
        for contact in contacts { _ = numbering.number(for: contact) }

        #expect(!numbering.isEmpty)
        for contact in contacts { numbering.forget(contact) }

        #expect(numbering.isEmpty)
    }

    @Test func forgettingSomethingNeverSeenChangesNothing() {
        var numbering = Numbering()
        let landed = numbering.number(for: StreamObject(1))

        numbering.forget(StreamObject(2))

        #expect(numbering.number(for: StreamObject(1)) == landed)
    }

    @Test func forgettingEverythingAtOnceEmptiesTheRegister() {
        var numbering = Numbering()
        _ = numbering.number(for: StreamObject(1))
        _ = numbering.number(for: StreamObject(2))

        numbering.forgetAll()

        #expect(numbering.isEmpty)
    }

    /// Restarting the count would hand a retired number to something else while a reader still held
    /// the old one.
    @Test func aNumberIsNeverHandedOutTwiceAfterForgettingEverything() {
        var numbering = Numbering()
        let retired = numbering.number(for: StreamObject(1))

        numbering.forgetAll()

        #expect(numbering.number(for: StreamObject(2)) != retired)
    }
}
