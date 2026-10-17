import Foundation
import Testing
import Recognition
import Trackpads

/// What the live pad draws, given what is on the glass: which dots a reading turns into, and how
/// the engine's answers cross into the pad's clock. Transitions are not pinned; a test cannot read
/// them.
@Suite @MainActor struct LivePadTests {
    private func dots(_ recogniser: Recogniser) -> [Pad.Dot] {
        LivePad.dots(recogniser.strokes, date: { Date(timeIntervalSinceReferenceDate: $0.value) })
    }

    private func hand(at x: Double, _ phase: Touch.Phase, from first: Int = 0) -> [Touch] {
        (first ..< first + 3).map { finger in
            Touch(
                identity: finger, trackpad: 1, point: Point(x: x + Double(finger - first) * 0.1, y: 0.5),
                phase: phase, size: .anyTrackpad)
        }
    }

    // MARK: - The light is the engine's chance

    /// The pad is handed the instant the window closes, never a flag read against the clock.
    @Test func aStrokeIsLitUntilItsWindowCloses() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)

        let closes = Date(timeIntervalSinceReferenceDate: Thresholds().tapWindow)
        #expect(dots(recogniser).map(\.light) == Array(repeating: .until(closes), count: 3))
    }

    @Test func aPressThatWouldClickIsLitAndPressed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)
        _ = recogniser.read(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 0.050)

        #expect(dots(recogniser).allSatisfy { $0.light == .on && $0.pressed })
    }

    /// A thumb resting since before the hand is a stroke of its own, and no part of the press.
    @Test func onlyTheFingersTheButtonHoldsAreDrawnPressed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Touch(
            identity: 9, trackpad: 1, point: Point(x: 0.1, y: 0.1), phase: .began, size: .anyTrackpad)
        _ = recogniser.read(.touches([thumb]), at: 0)
        _ = recogniser.read(.touches([thumb] + hand(at: 0.4, .began)), at: 1)
        _ = recogniser.read(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 1.050)

        #expect(dots(recogniser).map(\.pressed) == [false, true, true, true])
    }

    @Test func aHandThatClickedAndRestsIsDark() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)
        _ = recogniser.read(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 0.050)
        _ = recogniser.read(.released, at: 0.150)

        #expect(dots(recogniser).map(\.light) == [.out, .out, .out])
    }

    // MARK: - A swipe is acknowledged

    @Test func aHandThatSwipedAcknowledgesItsSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)
        _ = recogniser.read(.touches(hand(at: 0.6, .moved)), at: 1)

        let crossed = Date(timeIntervalSinceReferenceDate: 1)
        #expect(dots(recogniser).allSatisfy { $0.acknowledging == .swipe(at: crossed) && $0.light == .out })
    }

    // MARK: - What is drawn

    /// The engine keeps it in case the trackpad merely dropped it, but nothing in the stream says
    /// it is still there; kept on the pad, its dot would outstay the finger.
    @Test func aRestingFingerThatLiftsWhileOthersStayIsNotDrawn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches([finger(1, at: 0.1, .began)]), at: 0)
        _ = recogniser.read(.touches([finger(1, at: 0.1, .moved)] + hand(at: 0.4, .began, from: 2)), at: 0.9)
        _ = recogniser.read(.touches([finger(1, at: 0.1, .ended)] + hand(at: 0.4, .moved, from: 2)), at: 1.6)
        _ = recogniser.read(.touches(hand(at: 0.4, .moved, from: 2)), at: 1.7)

        #expect(dots(recogniser).count == 3)
    }

    /// The trackpad stops reporting a resting finger as others land beside it.
    @Test func aRestingFingerTheTrackpadHidesAsFingersLandIsStillDrawn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches([finger(1, at: 0.1, .began)]), at: 0)
        _ = recogniser.read(.touches([finger(1, at: 0.1, .ended)] + hand(at: 0.4, .began, from: 2)), at: 0.9)

        #expect(dots(recogniser).count == 4)
    }

    // MARK: - Giving way

    private func finger(_ identity: Int, at x: Double, _ phase: Touch.Phase) -> Touch {
        Touch(identity: identity, trackpad: 1, point: Point(x: x, y: 0.5), phase: phase, size: .anyTrackpad)
    }

    private func tap(at x: Double, then landing: Touch, into recogniser: inout Recogniser) -> GestureEvent? {
        var heard = recogniser.read(.touches([finger(1, at: x, .began)]), at: 0)
        heard += recogniser.read(.touches([finger(1, at: x, .ended)]), at: 0.050)
        heard += recogniser.read(.touches([landing]), at: 0.060)
        return heard.first { if case .tapped = $0 { true } else { false } }
    }

    private func givesWay(_ tap: GestureEvent, _ recogniser: Recogniser) throws -> Bool {
        let acknowledged = try #require(
            LivePad.acknowledgement(of: tap, heard: Date(), lastLanding: recogniser.lastLanding(on:)))
        return acknowledged.members.allSatisfy(\.givingWay)
    }

    /// Anywhere on the trackpad, whichever finger: the stream cannot say which.
    @Test func theHandLandingAgainMakesALiftedFingersDotGiveWay() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let tapped = try #require(tap(at: 0.2, then: finger(2, at: 0.8, .began), into: &recogniser))

        #expect(try givesWay(tapped, recogniser))
    }

    @Test func aDotStaysGivenWayAfterWhatLandedHasLeft() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let tapped = try #require(tap(at: 0.2, then: finger(2, at: 0.8, .began), into: &recogniser))
        _ = recogniser.read(.touches([finger(2, at: 0.8, .ended)]), at: 1)
        while let due = recogniser.deadline { _ = recogniser.advance(to: due) }

        #expect(recogniser.strokes.isEmpty)
        #expect(try givesWay(tapped, recogniser))
    }

    @Test func aFingerLandingOnAnotherTrackpadLeavesTheDotBe() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let elsewhere = Touch(
            identity: 2, trackpad: 2, point: Point(x: 0.5, y: 0.5), phase: .began, size: .anyTrackpad)
        let tapped = try #require(tap(at: 0.5, then: elsewhere, into: &recogniser))

        #expect(try !givesWay(tapped, recogniser))
    }

    @Test func aTapNothingFollowsKeepsItsDots() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        var heard = recogniser.read(.touches([finger(1, at: 0.5, .began)]), at: 0)
        heard += recogniser.read(.touches([finger(1, at: 0.5, .ended)]), at: 0.050)
        let tapped = try #require(heard.first { if case .tapped = $0 { true } else { false } })

        #expect(try !givesWay(tapped, recogniser))
    }

    /// In a rolling tap the first finger can lift before the last lands and still be one tap.
    @Test func aTapsOwnLandingNeverMakesItsDotsGiveWay() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        var heard = recogniser.read(.touches([finger(1, at: 0.3, .began)]), at: 0)
        heard += recogniser.read(.touches([finger(1, at: 0.3, .moved), finger(2, at: 0.5, .began)]), at: 0.060)
        heard += recogniser.read(.touches([finger(1, at: 0.3, .ended), finger(2, at: 0.5, .moved)]), at: 0.070)
        heard += recogniser.read(.touches([finger(2, at: 0.5, .moved), finger(3, at: 0.7, .began)]), at: 0.100)
        heard += recogniser.read(.touches([finger(2, at: 0.5, .ended), finger(3, at: 0.7, .moved)]), at: 0.120)
        heard += recogniser.read(.touches([finger(3, at: 0.7, .ended)]), at: 0.140)
        while let due = recogniser.deadline { heard += recogniser.advance(to: due) }
        let tapped = try #require(heard.first { if case .tapped = $0 { true } else { false } })
        let acknowledged = try #require(
            LivePad.acknowledgement(of: tapped, heard: Date(), lastLanding: recogniser.lastLanding(on:)))

        #expect(acknowledged.members.count == 3)
        #expect(acknowledged.members.allSatisfy { !$0.givingWay })
    }

    @Test func aClicksOwnLandingNeverMakesItsDotsGiveWay() throws {
        func contact(_ id: Int, landed: Instant, lifted: Instant?) -> Contact {
            Contact(
                id: id, trackpad: TrackpadNumber(value: 1), size: .anyTrackpad,
                origin: Position(x: Double(id) * 20, y: 20), position: Position(x: Double(id) * 20, y: 20),
                landed: landed, lifted: lifted, travel: Millimetres(0))
        }
        let clicked = GestureEvent.clicked(
            [contact(1, landed: 0, lifted: 0.100), contact(2, landed: 0.120, lifted: nil)], at: 0.200)

        let acknowledged = try #require(
            LivePad.acknowledgement(of: clicked, heard: Date(), lastLanding: { _ in 0.120 }))

        #expect(acknowledged.members.allSatisfy { !$0.givingWay })
    }

    /// A touch comes back within a dropout interval as often as not; a dot taken away would blink
    /// out and straight back.
    @Test func aFingerReportedGoneAMomentAgoIsStillDrawn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches([finger(1, at: 0.5, .began)]), at: 0)
        _ = recogniser.read(.touches([finger(1, at: 0.5, .ended)]), at: 0.400)
        _ = recogniser.read(.touches([finger(2, at: 0.8, .began)]), at: 0.420)

        #expect(dots(recogniser).count == 2)
    }

    // MARK: - Which dot is which

    /// A finger that lifts and lands again is a new contact with a new id: a second dot, never the
    /// first returning, which would brighten the fading ghost and drag it to the new spot.
    @Test func aDotIsNamedByItsContact() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)
        let first = dots(recogniser).map(\.id)
        _ = recogniser.read(.touches(hand(at: 0.41, .moved)), at: 0.020)
        let moved = dots(recogniser).map(\.id)
        _ = recogniser.read(.touches(hand(at: 0.41, .ended)), at: 0.040)
        _ = recogniser.read(.touches(hand(at: 0.41, .began, from: 3)), at: 1)
        let again = dots(recogniser).map(\.id)

        #expect(first == moved)
        #expect(Set(first).isDisjoint(with: again))
    }

    @Test func aTapIsHandedOverAsItsMembersAndItsInstant() throws {
        let heard = Date()
        let tap = Settled.tap(fingers: 3)

        let handed = try #require(
            LivePad.acknowledgement(of: .tapped(tap, at: 0), heard: heard, lastLanding: { _ in nil }))

        #expect(handed.members.map(\.id) == tap.contacts.map { AnyHashable($0.id) })
        #expect(handed.heard == heard)
    }

    @Test func aClicksFingersAreAcknowledgedAsATapsAre() throws {
        let fingers = Settled.tap(fingers: 3).contacts

        let handed = try #require(
            LivePad.acknowledgement(of: .clicked(fingers, at: 0), heard: Date(), lastLanding: { _ in nil }))

        #expect(handed.members.map(\.id) == fingers.map { AnyHashable($0.id) })
    }

    @Test func onlyATapOrAClickIsAcknowledged() {
        let fired = GestureEvent.fired(.tap(fingers: 3, count: 1), at: 0)
        let strayed = GestureEvent.strayed(Settled.tap(fingers: 3), at: 0)

        for event in [fired, strayed] {
            #expect(LivePad.acknowledgement(of: event, heard: Date(), lastLanding: { _ in nil }) == nil)
        }
    }

    /// A click's lift came after the release, which is all it can say of that finger.
    @Test func aClicksFingerStillDownGivesWayToALandingAfterTheRelease() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read(.touches(hand(at: 0.4, .began)), at: 0)
        _ = recogniser.read(.pressed(Press(button: 0, clicks: 1, flags: 0)), at: 0.050)
        let released = recogniser.read(.released, at: 0.150)
        let fingers = try #require(released.lazy.compactMap { event -> [Contact]? in
            if case let .clicked(fingers, _) = event { fingers } else { nil }
        }.first)
        let clicked = GestureEvent.clicked(fingers, at: 0.150)
        func handed(_ lastLanding: Instant) throws -> Pad.Acknowledgement {
            try #require(LivePad.acknowledgement(of: clicked, heard: Date(), lastLanding: { _ in lastLanding }))
        }

        let before = try handed(0)
        let after = try handed(0.300)

        #expect(fingers.allSatisfy { $0.lifted == nil })
        #expect(before.members.allSatisfy { !$0.givingWay })
        #expect(after.members.allSatisfy { $0.givingWay })
    }
}
