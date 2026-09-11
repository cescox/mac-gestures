import Foundation
import Testing
import struct Recognition.Gesture

/// The store: what is bound to each gesture, and what survives a relaunch. Each test uses a suite
/// of its own, never `UserDefaults.standard`: it would rebind the installed app.
@MainActor
@Suite struct BoundActionsTests {
    private static let gesture = Gesture(fingers: 3, taps: 2)

    /// The key a person types at `defaults read`. The scope segment is there although the only
    /// scope is global: the stored format is the painful half to change if per-app scope arrives.
    @Test func theKeyNamesTheScopeAndTheGesture() {
        #expect(BoundActions.key(for: Gesture(fingers: 3, taps: 2)) == "action.global.3F2")
        #expect(BoundActions.key(for: Gesture(fingers: 5, taps: 1)) == "action.global.5F1")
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
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        let store = BoundActions(defaults: suite.defaults)
        store[Self.gesture] = action

        #expect(BoundActions(defaults: suite.defaults)[Self.gesture] == action)
    }

    @Test func aGestureNobodyHasSetStoresNothing() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        _ = BoundActions(defaults: suite.defaults)

        #expect(suite.stored.isEmpty)
    }

    @Test func bindingNothingTakesTheKeyAwayAgain() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = BoundActions(defaults: suite.defaults)

        store[Self.gesture] = .middleClick
        store[Self.gesture] = nil

        #expect(store[Self.gesture] == nil)
        #expect(suite.stored.isEmpty)
    }

    /// A key apiece: one unreadable mapping costs only its own gesture.
    @Test func anUnreadableMappingCostsItsOwnGestureAndNoOther() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let neighbour = Gesture(fingers: 3, taps: 1)
        BoundActions(defaults: suite.defaults)[neighbour] = .middleClick
        suite.defaults.set(["kind": "somethingFromALaterVersion"],
                           forKey: BoundActions.key(for: Self.gesture))

        let store = BoundActions(defaults: suite.defaults)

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
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let unoffered = Gesture(fingers: 2, taps: 1)
        suite.defaults.set(BoundActions.stored(.middleClick), forKey: BoundActions.key(for: unoffered))

        #expect(BoundActions(defaults: suite.defaults)[unoffered] == nil)
    }
}
