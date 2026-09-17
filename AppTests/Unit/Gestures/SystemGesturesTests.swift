import Foundation
import Recognition
import Testing

/// Which gestures macOS has, read from the setting System Settings writes and kept current by
/// watching it. A suite of its own per test, never the real trackpad domain.
@MainActor
@Suite struct SystemGesturesTests {
    /// The value System Settings writes for *Tap with Three Fingers*, spelled here from the pane's
    /// behaviour so a wrong entry cannot agree with itself.
    private static let key = "TrackpadThreeFingerTapGesture"
    private static let tapWithThreeFingers = 2

    @Test func lookUpOnTakesEveryThreeFingerGestureAndNoOther() async {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let gestures = SystemGestures(domain: suite.name)

        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) != nil })
        for taps in OfferedGestures.tapCounts {
            let owner = gestures.owner(of: Gesture.taps(fingers: 3, count: taps))
            #expect(owner?.name == SystemGesture.lookUp.name)
        }
        #expect(gestures.owner(of: Gesture.taps(fingers: 4, count: 1)) == nil)
        #expect(gestures.owner(of: Gesture.taps(fingers: 5, count: 2)) == nil)
    }

    @Test func aSettingAlreadyOnIsReadAtOnce() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        let gestures = SystemGestures(domain: suite.name)

        #expect(gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) != nil)
    }

    /// Fail open: only the on-value means on. Anything else reads as the app's to act on, so the
    /// worst failure is both firing, never a binding silenced with nothing to say why.
    @Test(arguments: [0, 1, 3, true, "2"] as [any Sendable])
    func anythingButTheOnValueLeavesTheGestureToTheApp(stored: any Sendable) async {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let gestures = SystemGestures(domain: suite.name)

        suite.defaults.set(stored, forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) == nil })
    }

    /// A bool is not the number one, though both are stored as numbers. Each read is at
    /// construction with the key removed between, since the defaults treat `true` and 1 as the same
    /// value.
    @Test func aBoolIsNotTheOnValueOfAnOptionOnAtOne() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let onAtOne = SystemGesture.taking({ _ in true }, key: "switch", onValue: 1, name: "Switch")
        let gesture = Gesture.taps(fingers: 3, count: 1)

        suite.defaults.set(true, forKey: "switch")
        #expect(SystemGestures(entries: [onAtOne], domain: suite.name).owner(of: gesture) == nil)

        suite.defaults.removeObject(forKey: "switch")
        suite.defaults.set(1, forKey: "switch")
        #expect(SystemGestures(entries: [onAtOne], domain: suite.name).owner(of: gesture) != nil)
    }

    @Test func aRemovedKeyLeavesTheGestureToTheApp() async {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let gestures = SystemGestures(domain: suite.name)

        suite.defaults.removeObject(forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) == nil })
    }

    // MARK: -

    /// Whether `condition` comes true within the time a change takes to arrive: the watch answers
    /// on the next main-actor turn, not inside the write.
    private func settles(_ condition: @MainActor () -> Bool) async -> Bool {
        for _ in 0..<50 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }
}
