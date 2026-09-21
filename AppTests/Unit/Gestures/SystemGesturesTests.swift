import Foundation
import Recognition
import Testing

/// Which gestures macOS has, read from the settings System Settings writes and kept current by
/// watching them. A `Domains` of its own per test, never the real trackpad or Dock domain.
@MainActor
@Suite struct SystemGesturesTests {
    /// The value System Settings writes for *Tap with Three Fingers*, spelled here from the pane's
    /// behaviour so a wrong entry cannot agree with itself.
    private static let key = "TrackpadThreeFingerTapGesture"
    private static let tapWithThreeFingers = 2

    /// The keys the pane moves for its swipe options, and the value each holds under each choice.
    private static let threeFingerHorizontal = "TrackpadThreeFingerHorizSwipeGesture"
    private static let threeFingerVertical = "TrackpadThreeFingerVertSwipeGesture"
    private static let fourFingerHorizontal = "TrackpadFourFingerHorizSwipeGesture"
    private static let fourFingerVertical = "TrackpadFourFingerVertSwipeGesture"
    private static let pagesOn = 1
    private static let swipeOn = 2

    /// The Dock's own switch for each vertical option, never written on a Mac nobody has touched.
    private static let missionControlSwitch = "showMissionControlGestureEnabled"
    private static let appExposeSwitch = "showAppExposeGestureEnabled"

    @Test func lookUpOnTakesEveryThreeFingerTapAndNoOther() async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        let gestures = domains.gestures()

        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) != nil })
        for taps in OfferedGestures.tapCounts {
            let owner = gestures.owner(of: Gesture.taps(fingers: 3, count: taps))
            #expect(owner?.name == SystemGesture.lookUp.name)
        }
        #expect(gestures.owner(of: Gesture.taps(fingers: 4, count: 1)) == nil)
        #expect(gestures.owner(of: Gesture.taps(fingers: 5, count: 2)) == nil)
        for direction in OfferedGestures.directions {
            #expect(gestures.owner(of: Gesture.swipe(fingers: 3, direction)) == nil)
        }
    }

    /// macOS acts on four and five fingers under that choice too.
    @Test func spacesOnThreeFingersTakesTheHorizontalPairOfThreeFingersAndMore() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        let gestures = domains.gestures()

        for fingers in 3...5 {
            #expect(gestures.owner(of: Gesture.swipe(fingers: fingers, .left)) == SystemGesture.spacesWithThreeFingers)
            #expect(gestures.owner(of: Gesture.swipe(fingers: fingers, .right)) == SystemGesture.spacesWithThreeFingers)
        }
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) == nil)
    }

    /// The pane leaves the four-finger key on under the three-finger choice, so both are on at
    /// once.
    @Test func underTheThreeFingerChoiceTheFourFingerRowsNameIt() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerHorizontal)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .left)) == SystemGesture.spacesWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 5, .right)) == SystemGesture.spacesWithThreeFingers)
    }

    /// The pane writes the vertical key to that value too, and no vertical option is on at it.
    @Test func pagesOnThreeFingersIsTheSameKeyAtAnotherValue() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.pagesOn, forKey: Self.threeFingerHorizontal)
        suite.defaults.set(Self.pagesOn, forKey: Self.threeFingerVertical)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .left)) == SystemGesture.pagesWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .left)) == nil)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
    }

    @Test func theVerticalKeyIsMissionControlUpAndAppExposeDown() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()

        for fingers in 3...5 {
            #expect(gestures.owner(of: Gesture.swipe(fingers: fingers, .up)) == SystemGesture.missionControlWithThreeFingers)
            #expect(gestures.owner(of: Gesture.swipe(fingers: fingers, .down)) == SystemGesture.appExposeWithThreeFingers)
        }
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .left)) == nil)
    }

    @Test func twoOptionsOnAtOnceEachOwnTheirOwnRows() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.taps(fingers: 3, count: 2)) == SystemGesture.lookUp)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .left)) == SystemGesture.spacesWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .right)) == SystemGesture.spacesWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    @Test func theFourFingerOptionsReadTheirOwnKeys() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerHorizontal)
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .right)) == SystemGesture.spacesWithFourFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 5, .left)) == SystemGesture.spacesWithFourFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .up)) == SystemGesture.missionControlWithFourFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 5, .down)) == SystemGesture.appExposeWithFourFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .right)) == nil)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    @Test func aSettingAlreadyOnIsReadAtOnce() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) != nil)
    }

    /// Fail open: only the on-value means on. Anything else reads as the app's to act on, so the
    /// worst failure is both firing, never a binding silenced with nothing to say why.
    @Test(arguments: [0, 1, 3, true, "2"] as [any Sendable])
    func anythingButTheOnValueLeavesTheGestureToTheApp(stored: any Sendable) async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let gestures = domains.gestures()

        suite.defaults.set(stored, forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) == nil })
    }

    /// A bool is not the number one, though both are stored as numbers. Each read is at
    /// construction with the key removed between, since the defaults treat `true` and 1 as the same
    /// value.
    @Test func aBoolIsNotTheOnValueOfAnOptionOnAtOne() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        let onAtOne = SystemGesture.pagesWithThreeFingers
        let gesture = Gesture.swipe(fingers: 3, .left)

        suite.defaults.set(true, forKey: onAtOne.key)
        #expect(domains.gestures(entries: [onAtOne]).owner(of: gesture) == nil)

        suite.defaults.removeObject(forKey: onAtOne.key)
        suite.defaults.set(1, forKey: onAtOne.key)
        #expect(domains.gestures(entries: [onAtOne]).owner(of: gesture) != nil)
    }

    @Test func aRemovedKeyLeavesTheGestureToTheApp() async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let gestures = domains.gestures()

        suite.defaults.removeObject(forKey: Self.key)

        #expect(await settles { gestures.owner(of: Gesture.taps(fingers: 3, count: 1)) == nil })
    }

    /// The vertical key is on while either option is, so the Dock's switch says which. Written off,
    /// an option is off whatever the key holds.
    @Test func aDockSwitchWrittenOffTakesItsOptionOff() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(false, forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .up)) == SystemGesture.missionControlWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 4, .down)) == nil)
        #expect(gestures.isOn(.missionControlWithThreeFingers))
        #expect(!gestures.isOn(.appExposeWithThreeFingers))
        #expect(gestures.partner(of: .missionControlWithThreeFingers) == nil)

        domains.dock.defaults.set(false, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let reversed = domains.gestures()

        #expect(reversed.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(reversed.owner(of: Gesture.swipe(fingers: 4, .down)) == SystemGesture.appExposeWithThreeFingers)
    }

    @Test func bothOfThePairOnArePartners() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()

        #expect(gestures.partner(of: .missionControlWithFourFingers) == .appExposeWithFourFingers)
        #expect(gestures.partner(of: .appExposeWithFourFingers) == .missionControlWithFourFingers)
        #expect(gestures.partner(of: .spacesWithFourFingers) == nil)
    }

    /// The Dock writes a switch only when its row is touched; unwritten, Mission Control is on and
    /// App Exposé off. Anything but a bool reads the same way.
    @Test func anUnwrittenDockSwitchReadsAsTheMacsDefault() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set("1", forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()

        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .up)) == SystemGesture.missionControlWithThreeFingers)
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    /// The pane writes the Dock's switch alone when one of the pair is turned off.
    @Test func aDockSwitchMovedAfterReadingIsSeen() async {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let gestures = domains.gestures()
        #expect(gestures.owner(of: Gesture.swipe(fingers: 3, .down)) != nil)

        domains.dock.defaults.set(false, forKey: Self.appExposeSwitch)

        #expect(await settles { gestures.owner(of: Gesture.swipe(fingers: 3, .down)) == nil })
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
