import Foundation
import Testing
import enum Recognition.Direction
import struct Recognition.Gesture
import struct Trackpads.Claims

@MainActor
@Suite struct BoundActionsTests {
    private static let gesture = Gesture.tap(fingers: 3, count: 2)

    @Test func theKeyNamesTheScopeTheFingersTheKindAndTheTaps() {
        #expect(BoundActions.key(for: Gesture.tap(fingers: 3, count: 2)) == "action.global.3F.tap.2")
        #expect(BoundActions.key(for: Gesture.tap(fingers: 5, count: 1)) == "action.global.5F.tap.1")
        #expect(BoundActions.key(for: Gesture.swipe(fingers: 3, .left)) == "action.global.3F.swipe.left")
        #expect(BoundActions.key(for: Gesture.swipe(fingers: 4, .up)) == "action.global.4F.swipe.up")
        #expect(BoundActions.key(for: Gesture.click(fingers: 5)) == "action.global.5F.click")
        #expect(BoundActions.key(for: Gesture.move(fingers: 4)) == "action.global.4F.move")
    }

    @Test(arguments: [3, 4, 5])
    func aClickBindingIsStoredAndReadBackUnchanged(fingers: Int) {
        let domains = Domains()
        defer { domains.remove() }
        let click = Gesture.click(fingers: fingers)

        domains.boundActions()[click] = .middleClick

        #expect(domains.boundActions()[click] == .middleClick)
        #expect(domains.app.stored.keys.contains("action.global.\(fingers)F.click"))

        domains.boundActions()[click] = nil
        #expect(!domains.app.stored.keys.contains("action.global.\(fingers)F.click"))
        #expect(domains.boundActions()[click] == nil)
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
        #expect(store.status(of: .tap(fingers: 3, count: 1)) == nil)
    }

    @Test func aBoundGestureMacOSHasIsWithheldByItsOption() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.lookUp)
        let store = domains.boundActions()
        store[Self.gesture] = .middleClick

        #expect(store.status(of: Self.gesture) == .withheld(by: .macOS(.lookUp)))
        #expect(store[Self.gesture] == .middleClick)
    }

    /// The engine fires a count of one while the switch is off, so the row never runs.
    @Test func aBindingOnARowTheMultipleTapsSwitchHidesIsHidden() {
        let domains = Domains()
        defer { domains.remove() }
        let multipleTaps = MultipleTaps(isOn: false)
        let store = domains.boundActions { multipleTaps.isOn }
        let single = Gesture.tap(fingers: 3, count: 1)
        store[Self.gesture] = .middleClick
        store[single] = .middleClick

        #expect(store.status(of: Self.gesture) == .hidden)
        #expect(store.status(of: single) == .running(.middleClick))

        multipleTaps.isOn = true
        #expect(store.status(of: Self.gesture) == .running(.middleClick))
    }

    @Test func aHiddenRowMacOSAlsoHasIsHidden() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.lookUp)
        let store = domains.boundActions { false }
        store[Self.gesture] = .middleClick

        #expect(store.status(of: Self.gesture) == .hidden)
    }

    // MARK: - Middle Drag

    @Test(arguments: [3, 4, 5])
    func middleDragIsStoredAndReadBackUnchanged(fingers: Int) {
        let domains = Domains()
        defer { domains.remove() }
        let move = Gesture.move(fingers: fingers)

        domains.boundActions()[move] = .middleClick

        #expect(domains.boundActions()[move] == .middleClick)
        #expect(domains.boundActions().status(of: move) == .running(.middleClick))
        #expect(domains.app.stored.keys.contains("action.global.\(fingers)F.move"))
    }

    /// A moving hand cannot be both: the swipes keep their actions for when it is turned off.
    @Test func middleDragTakesItsCountsSwipesAndNothingElse() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        let others: [Gesture] = [
            .tap(fingers: 4, count: 1), .click(fingers: 4), .swipe(fingers: 3, .left),
            .swipe(fingers: 5, .up),
        ]
        for gesture in others { store[gesture] = .middleClick }
        store[.swipe(fingers: 4, .left)] = .middleClick

        store[.move(fingers: 4)] = .middleClick

        #expect(store.status(of: .swipe(fingers: 4, .left)) == .withheld(by: .middleDrag))
        #expect(store[.swipe(fingers: 4, .left)] == .middleClick)
        for gesture in others { #expect(store.status(of: gesture) == .running(.middleClick)) }

        store[.move(fingers: 4)] = nil
        #expect(store.status(of: .swipe(fingers: 4, .left)) == .running(.middleClick))
    }

    /// A row says who has its gesture whether or not anything is bound to it.
    @Test func aSwipeRowSaysMiddleDragHasItBoundOrNot() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[.move(fingers: 4)] = .middleClick

        #expect(store.owner(of: .swipe(fingers: 4, .left)) == .middleDrag)
        #expect(store.owner(of: .swipe(fingers: 3, .left)) == nil)
        #expect(store.owner(of: .move(fingers: 4)) == nil)
        #expect(store.owner(of: .click(fingers: 4)) == nil)
    }

    /// One macOS swipe of the count takes the whole moving hand, which then takes no swipe: the
    /// swipes macOS leaves free run.
    @Test func middleDragMacOSHasTakesNoSwipe() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.spacesWithFourFingers)
        let store = domains.boundActions()
        store[.move(fingers: 4)] = .middleClick
        store[.swipe(fingers: 4, .up)] = .middleClick

        #expect(store.owner(of: .move(fingers: 4)) == .macOS(.spacesWithFourFingers))
        #expect(store.status(of: .move(fingers: 4)) == .withheld(by: .macOS(.spacesWithFourFingers)))
        #expect(store.owner(of: .swipe(fingers: 4, .up)) == nil)
        #expect(store.status(of: .swipe(fingers: 4, .up)) == .running(.middleClick))
    }

    /// macOS's answer comes first, as it is the one the row shows.
    @Test func aSwipeMacOSHasIsWithheldByMacOSWhileMiddleDragIsOn() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.missionControlWithFourFingers)
        let store = domains.boundActions()
        store[.swipe(fingers: 4, .up)] = .middleClick
        store[.move(fingers: 4)] = .middleClick

        #expect(store.status(of: .swipe(fingers: 4, .up)) == .withheld(by: .macOS(.missionControlWithFourFingers)))
    }

    @Test func threeFingerDragTakesMiddleDragOnThreeFingers() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.threeFingerDrag)
        let store = domains.boundActions()
        store[.move(fingers: 3)] = .middleClick

        #expect(store.status(of: .move(fingers: 3)) == .withheld(by: .macOS(.threeFingerDrag)))
        #expect(store.claims == Claims())
    }

    /// Every press of the count is taken, bound or not: at the press nobody knows whether the hand
    /// will move.
    @Test func middleDragTakesItsCountsPressesAndScrolls() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()

        store[.move(fingers: 5)] = .middleClick

        #expect(store.claims == Claims(scrolls: [5], presses: [5]))
    }

    // MARK: - What runs

    @Test func whatRunsIsEveryBindingThatRuns() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[.tap(fingers: 3, count: 1)] = .middleClick
        store[.swipe(fingers: 3, .up)] = .middleClick
        store[.swipe(fingers: 4, .left)] = .middleClick

        #expect(Set(store.running) == [
            .tap(fingers: 3, count: 1), .swipe(fingers: 3, .up), .swipe(fingers: 4, .left),
        ])
        #expect(store.running.filter { $0.fingers == 5 }.isEmpty)
    }

    @Test func aWithheldOrHiddenBindingDoesNotRun() {
        let domains = Domains()
        defer { domains.remove() }
        domains.turnOn(.lookUp)
        let multipleTaps = MultipleTaps(isOn: false)
        let store = domains.boundActions { multipleTaps.isOn }
        store[.tap(fingers: 3, count: 1)] = .middleClick
        store[.tap(fingers: 4, count: 2)] = .middleClick

        #expect(store.running.isEmpty)

        multipleTaps.isOn = true
        #expect(store.running == [.tap(fingers: 4, count: 2)])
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

        #expect(store.claims.scrolls == [3])

        domains.turnOn(.missionControlWithThreeFingers)
        #expect(domains.boundActions().claims.scrolls.isEmpty)
    }

    @Test func threeFingerDragReleasesTheThreeFingerClaims() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[.click(fingers: 3)] = .middleClick
        store[.swipe(fingers: 3, .left)] = .middleClick
        store[.click(fingers: 4)] = .middleClick

        domains.turnOn(.threeFingerDrag)
        let reloaded = domains.boundActions()

        #expect(reloaded.claims.presses == [4])
        #expect(reloaded.claims.scrolls.isEmpty)
    }

    @Test func bindingASwipeClaimsItsCountAndATapClaimsNothing() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()

        store[Self.gesture] = .middleClick
        #expect(store.claims.scrolls.isEmpty)

        store[.swipe(fingers: 3, .left)] = .middleClick
        #expect(store.claims.scrolls == [3])
    }

    @Test func unbindingTheLastSwipeOnACountReleasesIt() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()
        store[.swipe(fingers: 3, .left)] = .middleClick
        store[.swipe(fingers: 3, .right)] = .middleClick

        store[.swipe(fingers: 3, .left)] = nil
        #expect(store.claims.scrolls == [3])

        store[.swipe(fingers: 3, .right)] = nil
        #expect(store.claims.scrolls.isEmpty)
    }

    @Test func bindingAClickClaimsItsCountsPressesAndNothingElse() {
        let domains = Domains()
        defer { domains.remove() }
        let store = domains.boundActions()

        store[Self.gesture] = .middleClick
        store[.swipe(fingers: 4, .left)] = .middleClick
        #expect(store.claims.presses.isEmpty)

        store[.click(fingers: 3)] = .middleClick
        #expect(store.claims.presses == [3])
        #expect(store.claims.scrolls == [4])

        store[.click(fingers: 3)] = nil
        #expect(store.claims.presses.isEmpty)
    }

    @Test(arguments: [1, 2])
    func aStoredClickOfOneOrTwoFingersClaimsNothing(fingers: Int) {
        let domains = Domains()
        defer { domains.remove() }
        domains.app.defaults.set(
            BoundActions.stored(.middleClick), forKey: BoundActions.key(for: .click(fingers: fingers)))

        #expect(domains.boundActions().claims.presses.isEmpty)
    }

    /// The writing and the reading name each field separately; only this catches them disagreeing.
    @Test(arguments: [
        Action.press(.keyCombination(KeyCombination(key: 9, modifiers: [.option, .shift, .command]))),
        .press(.keyCombination(KeyCombination(key: 53))),
        .press(.modifier(.rightOption)),
        .press(.mediaKey(.playPause)),
        .middleClick,
        .launch(.shortcut(name: "Start Recording")),
        .launch(.app(URL(fileURLWithPath: "/Applications/Calculator.app"))),
        .launch(.webAddress(URL(string: "https://example.com")!)),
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
        let neighbour = Gesture.tap(fingers: 3, count: 1)
        domains.boundActions()[neighbour] = .middleClick
        domains.app.defaults.set(
            ["kind": "somethingFromALaterVersion"], forKey: BoundActions.key(for: Self.gesture))

        let store = domains.boundActions()

        #expect(store[Self.gesture] == nil)
        #expect(store[neighbour] == .middleClick)
    }

    @Test func aBindingOfEveryKindStoredBeforeTheTwoFamiliesLoadsUnchanged() {
        let domains = Domains()
        defer { domains.remove() }
        let stored: [(key: String, entry: [String: Any], action: Action)] = [
            ("action.global.3F.tap.1", ["kind": "keyCombination", "key": 8, "modifiers": 16],
             .press(.keyCombination(KeyCombination(key: 8, modifiers: .command)))),
            ("action.global.3F.tap.2", ["kind": "modifier", "modifier": "rightOption"],
             .press(.modifier(.rightOption))),
            ("action.global.3F.tap.3", ["kind": "mediaKey", "mediaKey": "playPause"],
             .press(.mediaKey(.playPause))),
            ("action.global.4F.tap.1", ["kind": "middleClick"], .press(.middleButton)),
            ("action.global.4F.tap.2", ["kind": "runShortcut", "name": "Resize"],
             .launch(.shortcut(name: "Resize"))),
            ("action.global.4F.tap.3", ["kind": "openApp", "url": "file:///Applications/Safari.app/"],
             .launch(.app(URL(string: "file:///Applications/Safari.app/")!))),
            ("action.global.3F.swipe.left", ["kind": "openURL", "url": "https://example.com"],
             .launch(.webAddress(URL(string: "https://example.com")!))),
        ]
        for (key, entry, _) in stored { domains.app.defaults.set(entry, forKey: key) }

        let store = domains.boundActions()

        #expect(Set(stored.map(\.action.kind)) == Set(Action.Kind.allCases))
        for (key, _, action) in stored {
            let gesture = OfferedGestures.all.first { BoundActions.key(for: $0) == key }
            #expect(gesture.flatMap { store[$0] } == action, "\(key)")
        }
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
        let unoffered = Gesture.tap(fingers: 2, count: 1)
        domains.app.defaults.set(BoundActions.stored(.middleClick), forKey: BoundActions.key(for: unoffered))

        #expect(domains.boundActions()[unoffered] == nil)
    }
}

/// The Multiple taps switch as a test moves it; a class, so closure and test share it.
@MainActor
private final class MultipleTaps {
    var isOn: Bool
    init(isOn: Bool) { self.isOn = isOn }
}
