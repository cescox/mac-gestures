import Testing

import Recognition

@Suite struct NumberingTests {
    // MARK: - A number, and who keeps it

    @Test func theSameKeyKeepsItsNumber() {
        var numbering = Numbering()

        let first = numbering.number(for: 1)
        let second = numbering.number(for: 1)

        #expect(first == second)
    }

    @Test func twoTouchesGetDifferentNumbers() {
        var numbering = Numbering()

        #expect(numbering.number(for: 1) != numbering.number(for: 2))
    }

    // MARK: - Forgetting

    /// The count carries on rather than restarting, or a retired number would go to something else.
    @Test func forgettingEverythingRetiresTheNumbersRatherThanReusingThem() {
        var numbering = Numbering()
        let retired = numbering.number(for: 1)

        numbering.forgetAll()

        #expect(numbering.number(for: 1) != retired)
        #expect(numbering.number(for: 2) != retired)
    }
}
