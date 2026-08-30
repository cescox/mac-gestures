import Foundation
import Testing

@testable import Trackpads

@Suite struct NumberingTests {
    // MARK: - A number, and who keeps it

    /// Keyed with `isEqual:`, never on the object: the stream may hand out a fresh one per event.
    @Test func aFreshObjectForTheSameTouchKeepsItsNumber() {
        var numbering = Numbering()

        let first = numbering.number(for: StreamObject(1))
        let second = numbering.number(for: StreamObject(1))

        #expect(first == second)
    }

    @Test func twoTouchesGetDifferentNumbers() {
        var numbering = Numbering()

        #expect(numbering.number(for: StreamObject(1)) != numbering.number(for: StreamObject(2)))
    }

    // MARK: - Forgetting

    /// The count carries on rather than restarting, or a retired number would go to something else.
    @Test func forgettingEverythingRetiresTheNumbersRatherThanReusingThem() {
        var numbering = Numbering()
        let retired = numbering.number(for: StreamObject(1))

        numbering.forgetAll()

        #expect(numbering.number(for: StreamObject(1)) != retired)
        #expect(numbering.number(for: StreamObject(2)) != retired)
    }
}
