import Foundation
import Recognition
import Testing

/// What a gesture event sends out of the app, through a `PostingRecorder` and never the machine.
@MainActor
@Suite struct ActionRunnerTests {
    private static let gesture = Gesture.tap(fingers: 3, count: 1)

    private static let middleClick: [PostingRecorder.Post] = [
        .press(.middleButton), .release(.middleButton),
    ]

    /// Running on a tap would run twice for every double tap.
    @Test func aGestureEventThatIsNotAFiredGestureRunsNothing() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.runner.heard(.tapped(Settled.tap(fingers: 3), at: 0))
        watched.runner.heard(.strayed(Settled.strayed(travelling: 9), at: 0))

        #expect(watched.posting.isEmpty)
    }

    /// Ordinary pointing reaches a one-finger tap constantly.
    @Test func aGestureWithNothingBoundDoesNothing() {
        let watched = Watched()
        defer { watched.remove() }

        watched.runner.heard(.fired(Gesture.tap(fingers: 1, count: 1), at: 0))

        #expect(watched.posting.isEmpty)
    }

    @Test func theActionBoundToTheGestureThatFiredIsTheOneRun() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[.tap(fingers: 4, count: 2)] = .middleClick

        watched.runner.heard(.fired(Gesture.tap(fingers: 3, count: 2), at: 0))
        #expect(watched.posting.isEmpty)

        watched.runner.heard(.fired(Gesture.tap(fingers: 4, count: 2), at: 0))
        #expect(watched.posting.posted == Self.middleClick)
    }

    @Test func aClickRunsTheActionBoundToTheClickAndNotTheTapOfTheSameFingers() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[.click(fingers: 3)] = .middleClick

        watched.runner.heard(.fired(Gesture.tap(fingers: 3, count: 1), at: 0))
        #expect(watched.posting.isEmpty)

        watched.runner.heard(.fired(Gesture.click(fingers: 3), at: 0))
        #expect(watched.posting.posted == Self.middleClick)
    }

    @Test func aGestureOnAHiddenRowRunsNothingAndIsNotReported() {
        let watched = Watched(isMultiTapOn: false, macOSHas: .lookUp)
        defer { watched.remove() }
        let double = Gesture.tap(fingers: 3, count: 2)
        watched.store[double] = .middleClick

        watched.runner.heard(.fired(double, at: 0))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld.isEmpty)
    }

    // MARK: - A gesture macOS has

    @Test func aBoundGestureMacOSHasIsWithheldAndReported() {
        let watched = Watched(macOSHas: .lookUp)
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.runner.heard(.fired(Self.gesture, at: 0))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld == [Withheld(gesture: Self.gesture, by: .macOS(.lookUp))])
    }

    @Test func aBoundGestureMacOSDoesNotHaveIsPerformed() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.runner.heard(.fired(Self.gesture, at: 0))

        #expect(watched.posting.posted == Self.middleClick)
        #expect(watched.withheld.isEmpty)
    }

    @Test func aGestureMacOSHasWithNothingBoundReportsNothing() {
        let watched = Watched(macOSHas: .lookUp)
        defer { watched.remove() }

        watched.runner.heard(.fired(Self.gesture, at: 0))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld.isEmpty)
    }

    // MARK: - How each action leaves

    @Test func eachKindOfActionLeavesByItsOwnDoor() {
        let combination = KeyCombination(key: 9, modifiers: .command)
        let app = URL(fileURLWithPath: "/Applications/Safari.app")
        let page = URL(string: "https://example.com")!
        let cases: [(Action, (PostingRecorder) -> Bool)] = [
            (.press(.keyCombination(combination)), {
                $0.posted == [.press(.keyCombination(combination)), .release(.keyCombination(combination))]
            }),
            (.press(.modifier(.rightCommand)), {
                $0.posted == [.press(.modifier(.rightCommand)), .release(.modifier(.rightCommand))]
            }),
            (.press(.mediaKey(.mute)), {
                $0.posted == [.press(.mediaKey(.mute)), .release(.mediaKey(.mute))]
            }),
            (.middleClick, { $0.posted == Self.middleClick }),
            (.launch(.app(app)), {
                $0.appsOpened == [app] && $0.addressesOpened.isEmpty && $0.posted.isEmpty
            }),
            (.launch(.webAddress(page)), {
                $0.addressesOpened == [page] && $0.appsOpened.isEmpty && $0.posted.isEmpty
            }),
            (.launch(.shortcut(name: "Resize")), { $0.shortcutsRun == ["Resize"] && $0.posted.isEmpty }),
        ]

        for (action, sent) in cases {
            let watched = Watched()
            defer { watched.remove() }
            watched.store[Self.gesture] = action

            watched.runner.heard(.fired(Self.gesture, at: 0))

            #expect(sent(watched.posting), "\(action)")
        }
    }

    // MARK: - Middle Drag

    private static let move = Gesture.move(fingers: 3)

    /// Three fingers down on `trackpad` since the start, named by `id`.
    private static func hand(_ id: Int = 1, on trackpad: Int = 1) -> Stroke {
        Stroke(
            contacts: (0 ..< 3).map { finger in
                let at = Position(x: Double(20 + finger * 20), y: 20)
                return Contact(
                    id: id * 10 + finger, trackpad: TrackpadNumber(value: trackpad),
                    size: .anyTrackpad, origin: at, position: at, landed: 0, lifted: nil, travel: 0)
            },
            tapWindowCloses: Instant(0) + Thresholds().tapWindow)
    }

    private static func acceleration(_ trackingSpeed: Double = 1) -> PointerAcceleration {
        PointerAcceleration(trackingSpeed: trackingSpeed)
    }

    private static let magicTrackpad = 0.015

    /// Made since the hand landed.
    private static let slide = Slide(Displacement(dx: 3, dy: 0), since: 0)

    @Test func middleDragHoldsTheMiddleButtonFromTheBeginningToTheEnd() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let hand = Self.hand()
        let step = Displacement(dx: 1, dy: -0.5)

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
        watched.runner.heard(.moved(Self.move, hand.id, by: step, at: 0.060))
        watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))

        let acceleration = Self.acceleration()
        #expect(watched.posting.posted == [
            .press(.middleButton),
            .drag(.middleButton, by: acceleration.points(
                for: Self.slide.displacement, frame: Self.magicTrackpad, frames: 3)),
            .drag(.middleButton, by: acceleration.points(for: step, frame: Self.magicTrackpad)),
            .release(.middleButton),
        ])
    }

    /// A pressed hand's slide is measured from the press, so its frames are counted from there,
    /// not from the landing.
    @Test func theSlideBeforeTheDragIsSpreadOverTheFramesSinceItStarted() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let slide = Slide(Displacement(dx: 3, dy: 0), since: 0.200)

        watched.runner.heard(.began(Self.move, Self.hand(), by: slide, at: 0.245))

        #expect(watched.posting.posted.last == .drag(.middleButton, by: Self.acceleration().points(
            for: slide.displacement, frame: Self.magicTrackpad, frames: 3)))
    }

    /// The button goes up with the hand, however the bindings moved in between.
    @Test func theButtonIsReleasedAtTheEndEvenIfMiddleDragWasTurnedOff() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let hand = Self.hand()

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
        watched.store[Self.move] = nil
        watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))

        #expect(watched.posting.posted.last == .release(.middleButton))
        #expect(watched.posting.posted.filter { $0 == .release(.middleButton) }.count == 1)
    }

    @Test func turningMiddleDragOnMidHandDragsNothing() {
        let watched = Watched()
        defer { watched.remove() }
        let hand = Self.hand()

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
        watched.store[Self.move] = .middleClick
        watched.runner.heard(.moved(Self.move, hand.id, by: Displacement(dx: 1, dy: 0), at: 0.060))
        watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))

        #expect(watched.posting.isEmpty)
    }

    @Test func eachHandLetsGoOfItsOwnButtonOnly() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let (first, second) = (Self.hand(1), Self.hand(2, on: 2))

        watched.runner.heard(.began(Self.move, first, by: Self.slide, at: 0.045))
        watched.runner.heard(.began(Self.move, second, by: Self.slide, at: 0.050))
        watched.runner.heard(.ended(Self.move, first.id, at: 0.075))

        #expect(watched.posting.posted.filter { $0 == .release(.middleButton) }.count == 1)

        watched.runner.heard(.moved(Self.move, second.id, by: Displacement(dx: 1, dy: 0), at: 0.080))
        watched.runner.heard(.ended(Self.move, second.id, at: 0.095))
        #expect(watched.posting.posted.filter { $0 == .release(.middleButton) }.count == 2)
        #expect(watched.posting.posted.last == .release(.middleButton))
    }

    @Test func withMiddleDragOffAMovingHandPostsNothing() {
        let watched = Watched()
        defer { watched.remove() }
        let hand = Self.hand()

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
        watched.runner.heard(.moved(Self.move, hand.id, by: Displacement(dx: 1, dy: 0), at: 0.060))
        watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld.isEmpty)
    }

    @Test func middleDragMacOSHasIsWithheldAndReported() {
        let watched = Watched(macOSHas: .threeFingerDrag)
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let hand = Self.hand()

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
        watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld == [Withheld(gesture: Self.move, by: .macOS(.threeFingerDrag))])
    }

    @Test func aSwipeOnACountWithMiddleDragOnRunsNothing() {
        let watched = Watched()
        defer { watched.remove() }
        let swipe = Gesture.swipe(fingers: 3, .left)
        watched.store[swipe] = .press(.mediaKey(.mute))
        watched.store[Self.move] = .middleClick

        watched.runner.heard(.fired(swipe, at: 0.045))

        #expect(watched.posting.isEmpty)
        #expect(watched.withheld == [Withheld(gesture: swipe, by: .middleDrag)])
    }

    /// Read as each drag begins, so a change in System Settings reaches the next drag.
    @Test func eachDragMovesAtTheTrackingSpeedSetAsItBegan() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let step = Displacement(dx: 2, dy: 0)

        for (trackingSpeed, id) in [(1.0, 1), (3.0, 2)] {
            watched.trackingSpeed = trackingSpeed
            let hand = Self.hand(id)
            watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.045))
            watched.trackingSpeed = 0
            watched.runner.heard(.moved(Self.move, hand.id, by: step, at: 0.060))
            watched.runner.heard(.ended(Self.move, hand.id, at: 0.075))
        }

        let drags = watched.posting.posted.filter {
            if case .drag = $0 { true } else { false }
        }
        #expect(drags[1] == .drag(.middleButton, by: Self.acceleration(1).points(
            for: step, frame: Self.magicTrackpad)))
        #expect(drags[3] == .drag(.middleButton, by: Self.acceleration(3).points(
            for: step, frame: Self.magicTrackpad)))
    }

    /// The built-in trackpad reports at nearly twice the Magic Trackpad's rate; a frame is read
    /// from the trackpad's own reports, by the median, as a report's own interval jitters.
    @Test func aTrackpadsFrameIsReadFromItsOwnReports() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        let hand = Self.hand()
        let step = Displacement(dx: 2, dy: 0)
        // About the built-in trackpad's frame, in fractions a double holds exactly.
        let frame = 1.0 / 128
        let intervals = [1, 1, 0.5, 1, 1.5, 1, 1, 1].map { $0 * frame }

        watched.runner.heard(.began(Self.move, hand, by: Self.slide, at: 0.0625))
        var at = Instant(0.0625)
        for interval in intervals {
            at = at + interval
            watched.runner.heard(.moved(Self.move, hand.id, by: step, at: at))
        }

        #expect(watched.posting.posted.last == .drag(.middleButton, by: Self.acceleration().points(
            for: step, frame: frame)))
    }

    // MARK: - macOS's click, posted in its place

    /// Every press of a Middle Drag count is taken, so macOS made no click of its own.
    @Test func aStillPressNobodyBoundOnAMiddleDragCountClicks() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick

        watched.runner.heard(.fired(Gesture.click(fingers: 3), at: 0))

        #expect(watched.posting.posted == [.click])
    }

    @Test func aStillPressWithAClickBoundRunsTheClicksActionInstead() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.move] = .middleClick
        watched.store[.click(fingers: 3)] = .press(.mediaKey(.mute))

        watched.runner.heard(.fired(Gesture.click(fingers: 3), at: 0))

        #expect(watched.posting.posted == [.press(.mediaKey(.mute)), .release(.mediaKey(.mute))])
    }

    /// macOS clicked as the button went down, so a click here would be a second one.
    @Test func aPressNobodyBoundWithMiddleDragOffGivesNothingBack() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[.move(fingers: 4)] = .middleClick

        watched.runner.heard(.fired(Gesture.click(fingers: 3), at: 0))

        #expect(watched.posting.isEmpty)
    }

    // MARK: -

    private struct Withheld: Equatable {
        let gesture: Gesture
        let by: BoundActions.Owner
    }

    /// A class, because the runner's closures outlive the call that made them.
    @MainActor
    private final class Watched {
        let posting = PostingRecorder()
        var withheld: [Withheld] = []
        var trackingSpeed = 1.0

        let store: BoundActions
        private(set) var runner: ActionRunner!
        private let domains = Domains()

        init(isMultiTapOn: Bool = true, macOSHas option: SystemOption? = nil) {
            if let option { domains.turnOn(option) }
            store = domains.boundActions { isMultiTapOn }
            runner = ActionRunner(
                boundActions: store,
                posting: posting,
                trackingSpeed: { [weak self] in self?.trackingSpeed ?? 1 },
                withheld: { [weak self] gesture, owner, _ in
                    self?.withheld.append(Withheld(gesture: gesture, by: owner))
                })
        }

        func remove() { domains.remove() }
    }
}
