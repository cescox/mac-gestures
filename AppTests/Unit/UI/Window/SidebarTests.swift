import Testing
import enum Recognition.Gesture

/// Whether a gesture's sidebar row draws its mark: whether any row the page shows runs an action.
@MainActor
@Suite struct SidebarTests {
    private func store(_ domains: Domains) -> BoundActions {
        let store = domains.boundActions()
        store[.taps(fingers: 3, count: 1)] = .middleClick
        store[.taps(fingers: 3, count: 2)] = .middleClick
        store[.swipe(fingers: 3, .up)] = .middleClick
        store[.swipe(fingers: 4, .left)] = .middleClick
        return store
    }

    @Test func aPageAnswersForItsOwnBindings() {
        let domains = Domains()
        defer { domains.remove() }
        let store = store(domains)

        #expect(Sidebar.hasRunningAction(on: 3, in: store))
        #expect(Sidebar.hasRunningAction(on: 4, in: store))
        #expect(!Sidebar.hasRunningAction(on: 5, in: store))
    }

    @Test func aBindingMacOSIsUsingRunsNothing() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.missionControlWithThreeFingers)
        #expect(Sidebar.hasRunningAction(on: 3, in: store(domains)))

        domains.turnOn(.lookUp)
        #expect(!Sidebar.hasRunningAction(on: 3, in: store(domains)))
    }

    /// The engine fires a count of one while the switch is off, so a hidden row's binding is never
    /// asked for.
    @Test func aBindingOnARowTheMultipleTapsSwitchHidesDoesNotCount() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions(isMultiTapOn: false)
        store[.taps(fingers: 4, count: 2)] = .middleClick
        #expect(!Sidebar.hasRunningAction(on: 4, in: store))

        store.isMultiTapOn = true
        #expect(Sidebar.hasRunningAction(on: 4, in: store))
    }
}
