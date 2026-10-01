import Recognition
import Testing

/// Which action a fired gesture runs, decided without anything reaching the machine. The store is
/// real, on a `Domains` of its own; `perform` stands in for the door out of the app.
@MainActor
@Suite struct PerformerTests {
    private static let gesture = Gesture.taps(fingers: 3, count: 1)

    /// A refusal is not a gesture, and neither is a tap: firing on one would fire twice per double
    /// tap.
    @Test func anOutcomeThatIsNotAGestureFiresNothing() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.performer.heard(.accepted(Settled.tap(fingers: 3), at: 0))
        watched.performer.heard(.refused(Settled.refusal(travelling: 9), at: 0))

        #expect(watched.performed.isEmpty)
    }

    /// Ordinary pointing reaches a one-finger tap constantly.
    @Test func aGestureWithNothingBoundDoesNothing() {
        let watched = Watched()
        defer { watched.remove() }

        watched.performer.heard(.fired(Gesture.taps(fingers: 1, count: 1), at: 0))

        #expect(watched.performed.isEmpty)
    }

    @Test func theActionBoundToTheGestureThatFiredIsTheOneRun() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[.taps(fingers: 4, count: 2)] = .middleClick

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 2), at: 0))
        #expect(watched.performed.isEmpty)

        watched.performer.heard(.fired(Gesture.taps(fingers: 4, count: 2), at: 0))
        #expect(watched.performed == [.middleClick])
    }

    @Test func aClickRunsTheActionBoundToTheClickAndNotTheTapOfTheSameFingers() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[.click(fingers: 3)] = .middleClick

        watched.performer.heard(.fired(Gesture.taps(fingers: 3, count: 1), at: 0))
        #expect(watched.performed.isEmpty)

        watched.performer.heard(.fired(Gesture.click(fingers: 3), at: 0))
        #expect(watched.performed == [.middleClick])
    }

    // MARK: - A gesture macOS has

    @Test func aBoundGestureMacOSHasIsWithheldAndReported() {
        let watched = Watched(macOSHas: .lookUp)
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.performer.heard(.fired(Self.gesture, at: 0))

        #expect(watched.performed.isEmpty)
        #expect(watched.withheld == [Withheld(gesture: Self.gesture, by: SystemOption.lookUp.name)])
    }

    @Test func aBoundGestureMacOSDoesNotHaveIsPerformed() {
        let watched = Watched()
        defer { watched.remove() }
        watched.store[Self.gesture] = .middleClick

        watched.performer.heard(.fired(Self.gesture, at: 0))

        #expect(watched.performed == [.middleClick])
        #expect(watched.withheld.isEmpty)
    }

    @Test func aGestureMacOSHasWithNothingBoundReportsNothing() {
        let watched = Watched(macOSHas: .lookUp)
        defer { watched.remove() }

        watched.performer.heard(.fired(Self.gesture, at: 0))

        #expect(watched.performed.isEmpty)
        #expect(watched.withheld.isEmpty)
    }

    // MARK: -

    private struct Withheld: Equatable {
        let gesture: Gesture
        let by: String
    }

    /// Records what the performer performs. A class: a `Performer`'s closures outlive the call.
    @MainActor
    private final class Watched {
        var performed: [Action] = []
        var withheld: [Withheld] = []

        let store: BoundActions
        private(set) var performer: Performer!
        private let domains = Domains()

        /// `macOSHas` is turned on in the pane before the store is built, as a setting already on
        /// at launch is.
        init(macOSHas option: SystemOption? = nil) {
            if let option { domains.turnOn(option) }
            store = domains.boundActions()
            performer = Performer(
                boundActions: store,
                perform: { [weak self] in self?.performed.append($0) },
                withheld: { [weak self] gesture, owner, _ in
                    self?.withheld.append(Withheld(gesture: gesture, by: owner.name))
                })
        }

        func remove() { domains.remove() }
    }
}
