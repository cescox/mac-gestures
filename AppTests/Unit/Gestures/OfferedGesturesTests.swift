import enum Recognition.Direction
import struct Recognition.Gesture
import Testing

/// The offered gestures, as the rule they follow. `ScoreTests` holds no run past three taps, so a
/// tap count beyond that is offered unscored.
@Suite struct OfferedGesturesTests {
    /// Offering one or two fingers would bind an action to the pointer.
    @Test func neitherPointingNorScrollingIsOffered() {
        #expect(!OfferedGestures.fingerCounts.contains(1))
        #expect(!OfferedGestures.fingerCounts.contains(2))
    }

    @Test func aPageShowsItsClickThenItsTapsThenMiddleDragThenItsSwipes() {
        let boxes = OfferedGestures.boxes(fingers: 4)

        #expect(boxes[0].gestures == [.click(fingers: 4)])
        #expect(boxes[1].gestures == OfferedGestures.tapCounts.map { .tap(fingers: 4, count: $0) })
        #expect(boxes[2].gestures == [.move(fingers: 4)])
        #expect(boxes[3].gestures == [.left, .right, .up, .down].map { .swipe(fingers: 4, $0) })
    }

    @Test func noClickOfOneOrTwoFingersIsOffered() {
        let clicks = OfferedGestures.all.filter { $0.kind == .click }

        #expect(clicks.map(\.fingers) == OfferedGestures.fingerCounts)
    }

    @Test func everyRowOfABoxIsOfOneKind() {
        for fingers in OfferedGestures.fingerCounts {
            for box in OfferedGestures.boxes(fingers: fingers) {
                #expect(Set(box.gestures.map(Self.kind)).count == 1)
            }
        }
    }

    private static func kind(_ gesture: Gesture) -> String {
        switch gesture.kind {
        case .tap: "tap"
        case .swipe: "swipe"
        case .click: "click"
        case .move: "move"
        }
    }

    @Test func multipleTapsOffShowsTheSingleTapAloneAndEverySwipe() {
        let boxes = OfferedGestures.boxes(fingers: 3)
        let taps = boxes[1]
        let swipes = boxes[3]

        #expect(taps.shown(isMultiTapOn: false) == [.tap(fingers: 3, count: 1)])
        #expect(taps.gestures.count == OfferedGestures.tapCounts.count)
        #expect(swipes.shown(isMultiTapOn: false) == swipes.gestures)
        #expect(boxes[0].shown(isMultiTapOn: false) == boxes[0].gestures)
        #expect(boxes[2].shown(isMultiTapOn: false) == boxes[2].gestures)
    }

    @Test func multipleTapsOnShowsEveryRow() {
        for box in OfferedGestures.boxes(fingers: 3) {
            #expect(box.shown(isMultiTapOn: true) == box.gestures)
        }
    }

    @Test func theOfferIsEveryBoxOfEveryPage() {
        let offered = Set(OfferedGestures.all)
        let onThePages = OfferedGestures.fingerCounts.flatMap { fingers in
            OfferedGestures.boxes(fingers: fingers).flatMap(\.gestures)
        }

        #expect(offered == Set(onThePages))
        #expect(OfferedGestures.all.count == onThePages.count)
        #expect(offered.count == OfferedGestures.fingerCounts.count
            * (OfferedGestures.tapCounts.count + Direction.allCases.count + 2))
    }
}
