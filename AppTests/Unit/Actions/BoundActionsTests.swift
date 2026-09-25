import Foundation
import Testing
import enum Recognition.Direction
import enum Recognition.Gesture

@MainActor
@Suite struct BoundActionsTests {
    private static let gesture = Gesture.taps(fingers: 3, count: 2)

    @Test func theKeyNamesTheScopeTheFingersTheKindAndTheTaps() {
        #expect(BoundActions.key(for: Gesture.taps(fingers: 3, count: 2)) == "action.global.3F.tap.2")
        #expect(BoundActions.key(for: Gesture.taps(fingers: 5, count: 1)) == "action.global.5F.tap.1")
        #expect(BoundActions.key(for: Gesture.swipe(fingers: 3, .left)) == "action.global.3F.swipe.left")
        #expect(BoundActions.key(for: Gesture.swipe(fingers: 4, .up)) == "action.global.4F.swipe.up")
    }

    @Test(arguments: Direction.allCases)
    func aSwipeBindingIsStoredAndReadBackUnchanged(direction: Direction) {
        let domains = Domains()
        defer { domains.remove() }
        let swipe = Gesture.swipe(fingers: 4, direction)

        domains.boundActions()[swipe] = .middleClick

        #expect(domains.boundActions()[swipe] == .middleClick)
        #expect(domains.app.stored.keys.contains("action.global.4F.swipe.\(direction.rawValue)"))
    }

    // MARK: - What the app will act on

    @Test func aBoundGestureMacOSDoesNotHaveRuns() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[Self.gesture] = .middleClick

        #expect(store.status(of: Self.gesture) == .running(.middleClick))
        #expect(store.status(of: .taps(fingers: 3, count: 1)) == nil)
    }

    @Test func aBoundGestureMacOSHasIsWithheldByItsOption() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.lookUp)
        let store = domains.boundActions()
        store[Self.gesture] = .middleClick

        #expect(store.status(of: Self.gesture) == .withheld(by: .lookUp))
        #expect(store[Self.gesture] == .middleClick)
    }

    /// The engine fires a count of one while the switch is off, so the row never runs.
    @Test func aBindingOnARowTheMultipleTapsSwitchHidesIsHidden() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions(isMultiTapOn: false)
        let single = Gesture.taps(fingers: 3, count: 1)
        store[Self.gesture] = .middleClick
        store[single] = .middleClick

        #expect(store.status(of: Self.gesture) == .hidden)
        #expect(store.status(of: single) == .running(.middleClick))

        store.isMultiTapOn = true
        #expect(store.status(of: Self.gesture) == .running(.middleClick))
    }

    @Test func aHiddenRowMacOSAlsoHasIsHidden() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.lookUp)
        let store = domains.boundActions(isMultiTapOn: false)
        store[Self.gesture] = .middleClick

        #expect(store.status(of: Self.gesture) == .hidden)
    }

    // MARK: - What is claimed

    @Test func aSwipeMacOSHasClaimsNothing() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.pagesWithThreeFingers)
        domains.turnOn(.missionControlWithFourFingers)
        let store = domains.boundActions()
        store[.swipe(fingers: 3, .left)] = .middleClick
        store[.swipe(fingers: 3, .up)] = .middleClick
        store[.swipe(fingers: 4, .up)] = .middleClick

        #expect(store.claimed == [3])

        domains.turnOn(.missionControlWithThreeFingers)
        #expect(domains.boundActions().claimed.isEmpty)
    }

    @Test func bindingASwipeClaimsItsCountAndATapClaimsNothing() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()

        store[Self.gesture] = .middleClick
        #expect(store.claimed.isEmpty)

        store[.swipe(fingers: 3, .left)] = .middleClick
        #expect(store.claimed == [3])
    }

    @Test func unbindingTheLastSwipeOnACountReleasesIt() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[.swipe(fingers: 3, .left)] = .middleClick
        store[.swipe(fingers: 3, .right)] = .middleClick

        store[.swipe(fingers: 3, .left)] = nil
        #expect(store.claimed == [3])

        store[.swipe(fingers: 3, .right)] = nil
        #expect(store.claimed.isEmpty)
    }

    /// The writing and the reading name each field separately; only this catches them disagreeing.
    @Test(arguments: [
        Action.keyCombination(KeyCombination(key: 9, modifiers: [.option, .shift, .command])),
        .keyCombination(KeyCombination(key: 53)),
        .modifier(.rightOption),
        .mediaKey(.playPause),
        .middleClick,
        .runShortcut(name: "Start Recording"),
        .openApp(URL(fileURLWithPath: "/Applications/Calculator.app")),
        .openURL(URL(string: "https://example.com")!),
    ])
    func everyActionIsStoredAndReadBackUnchanged(action: Action) {
        let domains = Domains()
        defer { domains.remove() }

        let store = domains.boundActions()
        store[Self.gesture] = action

        #expect(domains.boundActions()[Self.gesture] == action)
    }

    @Test func aGestureNobodyHasSetStoresNothing() {
        let domains = Domains()
        defer { domains.remove() }

        _ = domains.boundActions()

        #expect(domains.app.stored.isEmpty)
    }

    @Test func bindingNothingTakesTheKeyAwayAgain() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()

        store[Self.gesture] = .middleClick
        store[Self.gesture] = nil

        #expect(store[Self.gesture] == nil)
        #expect(domains.app.stored.isEmpty)
    }

    /// A key apiece: one unreadable mapping costs only its own gesture.
    @Test func anUnreadableMappingCostsItsOwnGestureAndNoOther() {
        let domains = Domains()
        defer { domains.remove() }
        let neighbour = Gesture.taps(fingers: 3, count: 1)
        domains.boundActions()[neighbour] = .middleClick
        domains.app.defaults.set(
            ["kind": "somethingFromALaterVersion"], forKey: BoundActions.key(for: Self.gesture))

        let store = domains.boundActions()

        #expect(store[Self.gesture] == nil)
        #expect(store[neighbour] == .middleClick)
    }

    @Test func aFieldStoredWithTheWrongTypeIsNotABinding() {
        #expect(BoundActions.action(from: ["kind": "keyCombination", "key": "8", "modifiers": 1]) == nil)
        #expect(BoundActions.action(from: ["kind": "modifier", "modifier": "leftPinkie"]) == nil)
        #expect(BoundActions.action(from: ["kind": "openURL", "url": 3]) == nil)
        #expect(BoundActions.action(from: [:]) == nil)
    }

    @Test func onlyOfferedGesturesAreLoaded() {
        let domains = Domains()
        defer { domains.remove() }
        let unoffered = Gesture.taps(fingers: 2, count: 1)
        domains.app.defaults.set(BoundActions.stored(.middleClick), forKey: BoundActions.key(for: unoffered))

        #expect(domains.boundActions()[unoffered] == nil)
    }
}
