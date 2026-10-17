import Testing

import Recognition

/// Whether what a stroke's hand does next can still make a gesture, and until when.
@Suite struct StrokeTests {
    private func chances(_ recogniser: Recogniser) -> [Stroke.Chance] {
        recogniser.strokes.map(\.chance)
    }

    @Test func aStrokeStillDownHasUntilItsTapWindowCloses() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(chances(recogniser) == [.closes(Instant(0) + Thresholds().tapWindow)])
    }

    /// Nothing falls due at a window's close; an instant already passed is how a stroke that can no
    /// longer tap reads.
    @Test func aStrokeDownPastItsWindowKeepsTheInstantItClosed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(stream.report(), at: 1)

        #expect(chances(recogniser) == [.closes(Instant(0) + Thresholds().tapWindow)])
    }

    @Test func aStrokeInThePalmGuardHasNone() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, at: brush)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(chances(recogniser) == [.closed])
    }

    @Test func aPressThatWouldClickIsOpenPastTheWindow() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        _ = recogniser.read(stream.report(), at: 1)

        #expect(chances(recogniser) == [.open])
    }

    @Test func aPressHeardWithOnlyARestingThumbIsClosed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: thumb)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 2.000)
        stream.lands(2, at: Position(x: 60, y: 60))
        stream.lands(3, at: Position(x: 80, y: 60))
        stream.lands(4, at: Position(x: 100, y: 60))
        _ = recogniser.read(stream.report(), at: 1.999_9)

        #expect(!chances(recogniser).contains(.open))
    }

    @Test func aPressThatSlidIsClosed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        stream.lands(4)
        _ = recogniser.read(stream.report(), at: 0.100)
        stream.moves(4, to: middleOfTheGlass + Displacement(dx: 40, dy: 0))
        _ = recogniser.read(stream.report(), at: 0.200)

        let hand = recogniser.strokes.first { $0.fingers == 3 }
        #expect(hand?.chance == .closed)
    }

    @Test func aHandThatSwipedIsClosedWhetherOrNotItPressedFirst() {
        for pressed in [false, true] {
            var recogniser = Recogniser(thresholds: Thresholds())
            var stream = Reporting()

            stream.lands(1, 2, 3)
            _ = recogniser.read(stream.report(), at: 0)
            if pressed { _ = recogniser.read(.pressed(.left), at: 0.050) }
            stream.moves(1, 2, 3, to: pastTheDrift)
            _ = recogniser.read(stream.report(), at: 0.100)

            #expect(chances(recogniser) == [.closed])
        }
    }

    @Test func aHandThatSwipedThenPressesStillIsOpen() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(.pressed(.left), at: 0.200)
        _ = recogniser.read(stream.report(), at: 0.250)

        #expect(chances(recogniser) == [.open])
    }

    @Test func aHandThatClickedAndRestsIsClosed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        _ = recogniser.read(.released, at: 0.150)

        #expect(chances(recogniser) == [.closed])
    }
}
