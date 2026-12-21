import Foundation
import Recognition
import Testing

/// Which gestures macOS has, read from the settings System Settings writes and kept current by
/// watching them.
@MainActor
@Suite struct SystemOptionsTests {
    /// The value System Settings writes for *Tap with Three Fingers*, spelled here from the pane's
    /// behaviour so a wrong entry cannot agree with itself.
    private static let key = "TrackpadThreeFingerTapGesture"
    private static let tapWithThreeFingers = 2

    /// The keys the pane moves for its swipe options, and the value each holds under each choice.
    private static let threeFingerHorizontal = "TrackpadThreeFingerHorizSwipeGesture"
    private static let threeFingerVertical = "TrackpadThreeFingerVertSwipeGesture"
    private static let fourFingerHorizontal = "TrackpadFourFingerHorizSwipeGesture"
    private static let fourFingerVertical = "TrackpadFourFingerVertSwipeGesture"
    private static let fourFingerPinch = "TrackpadFourFingerPinchGesture"
    private static let fiveFingerPinch = "TrackpadFiveFingerPinchGesture"
    private static let pagesOn = 1
    private static let swipeOn = 2

    /// The Dock's own switch for each vertical option, never written on a Mac nobody has touched.
    private static let missionControlSwitch = "showMissionControlGestureEnabled"
    private static let appExposeSwitch = "showAppExposeGestureEnabled"
    private static let showDesktopSwitch = "showDesktopGestureEnabled"

    @Test func lookUpOnTakesEveryThreeFingerTapAndNoOther() async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        let options = domains.options()

        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        #expect(await eventually { options.owner(of: Gesture.tap(fingers: 3, count: 1)) != nil })
        for taps in OfferedGestures.tapCounts {
            let owner = options.owner(of: Gesture.tap(fingers: 3, count: taps))
            #expect(owner?.name == SystemOption.lookUp.name)
        }
        #expect(options.owner(of: Gesture.tap(fingers: 4, count: 1)) == nil)
        #expect(options.owner(of: Gesture.tap(fingers: 5, count: 2)) == nil)
        for direction in OfferedGestures.directions {
            #expect(options.owner(of: Gesture.swipe(fingers: 3, direction)) == nil)
        }
    }

    /// Accessibility keeps *Three Finger Drag* as a boolean, which `defaults read` hides by
    /// printing 1.
    @Test func threeFingerDragStoredTrueHasTheThreeFingerClick() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(true, forKey: "TrackpadThreeFingerDrag")

        #expect(domains.options().owner(of: Gesture.click(fingers: 3)) == SystemOption.threeFingerDrag)
    }

    /// A number, even 1, is not what Accessibility writes, so the three-finger click stays the
    /// app's.
    @Test(arguments: [false, 0, 1, 2] as [any Sendable])
    func threeFingerDragStoredAnyOtherWayLeavesTheClickToTheApp(stored: any Sendable) {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(stored, forKey: "TrackpadThreeFingerDrag")

        #expect(domains.options().owner(of: Gesture.click(fingers: 3)) == nil)
    }

    /// Three fingers moving drag before anything else can act on them.
    @Test func threeFingerDragOwnsTheThreeFingerSwipesBeforeAnySwipeOption() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(true, forKey: "TrackpadThreeFingerDrag")
        domains.trackpad.defaults.set(Self.pagesOn, forKey: Self.threeFingerHorizontal)

        #expect(domains.options().owner(of: Gesture.swipe(fingers: 3, .left)) == SystemOption.threeFingerDrag)
    }

    /// macOS acts on four and five fingers under that choice too.
    @Test func spacesOnThreeFingersTakesTheHorizontalPairOfThreeFingersAndMore() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        let options = domains.options()

        for fingers in 3...5 {
            #expect(options.owner(of: Gesture.swipe(fingers: fingers, .left)) == SystemOption.spacesWithThreeFingers)
            #expect(options.owner(of: Gesture.swipe(fingers: fingers, .right)) == SystemOption.spacesWithThreeFingers)
        }
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(options.owner(of: Gesture.tap(fingers: 3, count: 1)) == nil)
    }

    /// The pane leaves the four-finger key on under the three-finger choice, so both are on at
    /// once.
    @Test func underTheThreeFingerChoiceTheFourFingerRowsNameIt() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerHorizontal)
        let options = domains.options()

        #expect(options.owner(of: Gesture.swipe(fingers: 4, .left)) == SystemOption.spacesWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 5, .right)) == SystemOption.spacesWithThreeFingers)
    }

    /// The pane writes the vertical key to that value too, and no vertical option is on at it.
    @Test func pagesOnThreeFingersIsTheSameKeyAtAnotherValue() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.pagesOn, forKey: Self.threeFingerHorizontal)
        suite.defaults.set(Self.pagesOn, forKey: Self.threeFingerVertical)
        let options = domains.options()

        #expect(options.owner(of: Gesture.swipe(fingers: 3, .left)) == SystemOption.pagesWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 4, .left)) == nil)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
    }

    @Test func theVerticalKeyIsMissionControlUpAndAppExposeDown() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let options = domains.options()

        for fingers in 3...5 {
            #expect(options.owner(of: Gesture.swipe(fingers: fingers, .up)) == SystemOption.missionControlWithThreeFingers)
            #expect(options.owner(of: Gesture.swipe(fingers: fingers, .down)) == SystemOption.appExposeWithThreeFingers)
        }
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .left)) == nil)
    }

    @Test func twoOptionsOnAtOnceEachOwnTheirOwnRows() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        suite.defaults.set(Self.swipeOn, forKey: Self.threeFingerHorizontal)
        let options = domains.options()

        #expect(options.owner(of: Gesture.tap(fingers: 3, count: 2)) == SystemOption.lookUp)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .left)) == SystemOption.spacesWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 4, .right)) == SystemOption.spacesWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    @Test func theFourFingerOptionsReadTheirOwnKeys() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerHorizontal)
        suite.defaults.set(Self.swipeOn, forKey: Self.fourFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let options = domains.options()

        #expect(options.owner(of: Gesture.swipe(fingers: 4, .right)) == SystemOption.spacesWithFourFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 5, .left)) == SystemOption.spacesWithFourFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 4, .up)) == SystemOption.missionControlWithFourFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 5, .down)) == SystemOption.appExposeWithFourFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .right)) == nil)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    @Test func aSettingAlreadyOnIsReadAtOnce() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)

        let options = domains.options()

        #expect(options.owner(of: Gesture.tap(fingers: 3, count: 1)) != nil)
    }

    /// Fail open: only the on-value means on. Anything else reads as the app's to act on, so the
    /// worst failure is both firing, never a binding silenced with nothing to say why.
    @Test(arguments: [0, 1, 3, true, "2"] as [any Sendable])
    func anythingButTheOnValueLeavesTheGestureToTheApp(stored: any Sendable) async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let options = domains.options()

        suite.defaults.set(stored, forKey: Self.key)

        #expect(await eventually { options.owner(of: Gesture.tap(fingers: 3, count: 1)) == nil })
    }

    /// A bool is not the number one, though both are stored as numbers. Each read is at
    /// construction with the key removed between, since the defaults treat `true` and 1 as the same
    /// value.
    @Test func aBoolIsNotTheOnValueOfAnOptionOnAtOne() {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        let onAtOne = SystemOption.pagesWithThreeFingers
        let gesture = Gesture.swipe(fingers: 3, .left)

        suite.defaults.set(true, forKey: onAtOne.key)
        #expect(domains.options(entries: [onAtOne]).owner(of: gesture) == nil)

        suite.defaults.removeObject(forKey: onAtOne.key)
        suite.defaults.set(1, forKey: onAtOne.key)
        #expect(domains.options(entries: [onAtOne]).owner(of: gesture) != nil)
    }

    @Test func aRemovedKeyLeavesTheGestureToTheApp() async {
        let domains = Domains()
        defer { domains.remove() }
        let suite = domains.trackpad
        suite.defaults.set(Self.tapWithThreeFingers, forKey: Self.key)
        let options = domains.options()

        suite.defaults.removeObject(forKey: Self.key)

        #expect(await eventually { options.owner(of: Gesture.tap(fingers: 3, count: 1)) == nil })
    }

    /// The vertical key is on while either option is, so the Dock's switch says which. Written off,
    /// an option is off whatever the key holds.
    @Test func aDockSwitchWrittenOffTakesItsOptionOff() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(false, forKey: Self.appExposeSwitch)
        let options = domains.options()

        #expect(options.owner(of: Gesture.swipe(fingers: 3, .up)) == SystemOption.missionControlWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 4, .down)) == nil)
        #expect(options.isOn(.missionControlWithThreeFingers))
        #expect(!options.isOn(.appExposeWithThreeFingers))
        #expect(options.options(freeing: Gesture.swipe(fingers: 3, .up)) == [.missionControlWithThreeFingers])

        domains.dock.defaults.set(false, forKey: Self.missionControlSwitch)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let reversed = domains.options()

        #expect(reversed.owner(of: Gesture.swipe(fingers: 3, .up)) == nil)
        #expect(reversed.owner(of: Gesture.swipe(fingers: 4, .down)) == SystemOption.appExposeWithThreeFingers)
    }

    /// One of the pair moves the other, so freeing a swipe of one names both while both are on.
    @Test func bothOfThePairOnAreChangedTogether() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let options = domains.options()

        let pair: [SystemOption] = [.missionControlWithFourFingers, .appExposeWithFourFingers]
        #expect(options.options(freeing: Gesture.swipe(fingers: 4, .up)) == pair)
        #expect(options.options(freeing: Gesture.swipe(fingers: 4, .down)) == pair)
        #expect(options.options(freeing: Gesture.swipe(fingers: 4, .left)).isEmpty)
    }

    /// As a Mac ships: both horizontal and both vertical keys on, the Dock's switches unwritten.
    /// Every count's moving hand is taken, and each setting is named once, though its four-finger
    /// key is on too.
    @Test func asShippedEveryMoveIsTakenByTwoSettings() {
        let domains = Domains()
        defer { domains.remove() }
        for key in [Self.threeFingerHorizontal, Self.threeFingerVertical, Self.fourFingerHorizontal, Self.fourFingerVertical] {
            domains.trackpad.defaults.set(Self.swipeOn, forKey: key)
        }
        let options = domains.options()

        for fingers in 3...5 {
            #expect(options.owner(of: Gesture.move(fingers: fingers)) == .spacesWithThreeFingers)
            #expect(options.options(freeing: Gesture.move(fingers: fingers)) == [.spacesWithThreeFingers, .missionControlWithThreeFingers], "\(fingers)")
        }
    }

    /// Settings on four fingers leave three free, and take four and five.
    @Test func onFourFingersTheThreeFingerMoveIsFree() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerHorizontal)
        let options = domains.options()

        #expect(options.owner(of: Gesture.move(fingers: 3)) == nil)
        #expect(options.options(freeing: Gesture.move(fingers: 3)).isEmpty)
        #expect(options.options(freeing: Gesture.move(fingers: 5)) == [.spacesWithFourFingers])
    }

    /// Three Finger Drag is in another pane, and is named with the swipe settings beside it.
    @Test func threeFingerDragTakesTheThreeFingerMoveBesideTheSwipeSettings() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(true, forKey: "TrackpadThreeFingerDrag")
        domains.trackpad.defaults.set(Self.pagesOn, forKey: Self.threeFingerHorizontal)
        let options = domains.options()

        #expect(options.options(freeing: Gesture.move(fingers: 3)) == [.threeFingerDrag, .pagesWithThreeFingers])
        #expect(options.owner(of: Gesture.move(fingers: 4)) == nil)
    }

    /// The Dock writes a switch only when its row is touched; unwritten, Mission Control is on and
    /// App Exposé off. Anything but a bool reads the same way.
    @Test func anUnwrittenDockSwitchReadsAsTheMacsDefault() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set("1", forKey: Self.appExposeSwitch)
        let options = domains.options()

        #expect(options.owner(of: Gesture.swipe(fingers: 3, .up)) == SystemOption.missionControlWithThreeFingers)
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .down)) == nil)
    }

    /// macOS 27 moves both pinch keys together while either pinch option is on, and keeps Show
    /// Desktop's own switch in the Dock; unwritten, it is on.
    @Test func eitherPinchOptionOnTakesTheFiveFingerMove() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerPinch)
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fiveFingerPinch)
        let options = domains.options()

        #expect(options.owner(of: Gesture.move(fingers: 5)) == .apps)
        #expect(options.options(freeing: Gesture.move(fingers: 5)) == [.apps, .showDesktop])
        #expect(options.owner(of: Gesture.move(fingers: 4)) == nil)
    }

    /// Show Desktop turned off writes its Dock switch alone, leaving the pinch keys to Apps.
    @Test func showDesktopSwitchedOffLeavesAppsAlone() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerPinch)
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fiveFingerPinch)
        domains.dock.defaults.set(false, forKey: Self.showDesktopSwitch)

        #expect(domains.options().options(freeing: Gesture.move(fingers: 5)) == [.apps])
    }

    /// Before macOS 27 each pinch option had a key of its own.
    @Test func eachPinchKeyAloneIsItsOwnOption() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fiveFingerPinch)
        #expect(domains.options().options(freeing: Gesture.move(fingers: 5)) == [.showDesktop])

        domains.trackpad.defaults.set(0, forKey: Self.fiveFingerPinch)
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.fourFingerPinch)
        #expect(domains.options().options(freeing: Gesture.move(fingers: 5)) == [.apps])
    }

    /// Both off, the pane writes both keys off, and five fingers are the app's.
    @Test func bothPinchOptionsOffLeaveTheFiveFingerMoveToTheApp() {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(0, forKey: Self.fourFingerPinch)
        domains.trackpad.defaults.set(0, forKey: Self.fiveFingerPinch)
        domains.dock.defaults.set(false, forKey: Self.showDesktopSwitch)

        #expect(domains.options().owner(of: Gesture.move(fingers: 5)) == nil)
    }

    /// The pane writes the Dock's switch alone when one of the pair is turned off.
    @Test func aDockSwitchMovedAfterReadingIsSeen() async {
        let domains = Domains()
        defer { domains.remove() }
        domains.trackpad.defaults.set(Self.swipeOn, forKey: Self.threeFingerVertical)
        domains.dock.defaults.set(true, forKey: Self.appExposeSwitch)
        let options = domains.options()
        #expect(options.owner(of: Gesture.swipe(fingers: 3, .down)) != nil)

        domains.dock.defaults.set(false, forKey: Self.appExposeSwitch)

        #expect(await eventually { options.owner(of: Gesture.swipe(fingers: 3, .down)) == nil })
    }
}
