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
        #expect(watched.withheld == [Withheld(gesture: Self.gesture, by: SystemOption.lookUp.name)])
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

    // MARK: -

    private struct Withheld: Equatable {
        let gesture: Gesture
        let by: String
    }

    /// A class, because the runner's closures outlive the call that made them.
    @MainActor
    private final class Watched {
        let posting = PostingRecorder()
        var withheld: [Withheld] = []

        let store: BoundActions
        private(set) var runner: ActionRunner!
        private let domains = Domains()

        init(isMultiTapOn: Bool = true, macOSHas option: SystemOption? = nil) {
            if let option { domains.turnOn(option) }
            store = domains.boundActions { isMultiTapOn }
            runner = ActionRunner(
                boundActions: store,
                posting: posting,
                withheld: { [weak self] gesture, owner, _ in
                    self?.withheld.append(Withheld(gesture: gesture, by: owner.name))
                })
        }

        func remove() { domains.remove() }
    }
}
