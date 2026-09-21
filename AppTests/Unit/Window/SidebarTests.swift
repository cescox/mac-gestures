import Testing
import enum Recognition.Gesture

/// What a gesture's sidebar row counts: rows with an action set, and how many macOS is using.
@MainActor
@Suite struct SidebarTests {
    private func store(_ domains: Domains) -> BoundActions {
        let store = domains.store()
        store[.taps(fingers: 3, count: 1)] = .middleClick
        store[.taps(fingers: 3, count: 2)] = .middleClick
        store[.swipe(fingers: 3, .up)] = .middleClick
        store[.swipe(fingers: 4, .left)] = .middleClick
        return store
    }

    @Test func countsThePagesOwnBindings() {
        let domains = Domains()
        defer { domains.remove() }
        let store = store(domains)
        let actions = Sidebar.Actions(on: 3, in: store, isMultiTapOn: true)

        #expect(actions == Sidebar.Actions(bound: 3, usedByMacOS: 0))
        #expect(actions.running == 3)
        #expect(Sidebar.Actions(on: 5, in: store, isMultiTapOn: true) == Sidebar.Actions(bound: 0, usedByMacOS: 0))
    }

    @Test func aBoundGestureMacOSIsUsingIsSetAndNotRunning() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.missionControlWithThreeFingers)
        let oneTaken = Sidebar.Actions(on: 3, in: store(domains), isMultiTapOn: true)
        #expect(oneTaken == Sidebar.Actions(bound: 3, usedByMacOS: 1))
        #expect(oneTaken.running == 2)

        domains.turnOn(.lookUp)
        let allTaken = Sidebar.Actions(on: 3, in: store(domains), isMultiTapOn: true)
        #expect(allTaken.running == 0)
    }

    /// The engine fires a count of one while the switch is off, so a hidden row's binding is never
    /// asked for.
    @Test func aBindingOnARowTheMultipleTapsSwitchHidesIsNotCounted() {
        let domains = Domains()
        defer { domains.remove() }
        let actions = Sidebar.Actions(on: 3, in: store(domains), isMultiTapOn: false)

        #expect(actions == Sidebar.Actions(bound: 2, usedByMacOS: 0))
    }
}
