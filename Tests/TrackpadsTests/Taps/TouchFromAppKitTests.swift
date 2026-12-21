import AppKit
import Testing

import Recognition

@testable import Trackpads

/// What a touch from AppKit becomes in the stream's words. A whole `NSTouch` cannot be made outside
/// AppKit, so its two conversions are pinned on their own.
@Suite struct TouchFromAppKitTests {
    @Test(arguments: [
        (NSTouch.Phase.began, Touch.Phase.began),
        (.moved, .moved),
        (.stationary, .stationary),
        (.ended, .ended),
        (.cancelled, .cancelled),
    ])
    func eachPhaseTheStreamReportsIsMappedToItsOwn(_ pair: (NSTouch.Phase, Touch.Phase)) {
        #expect(Touch.Phase(pair.0) == pair.1)
    }

    @Test func aSizeInPointsIsHeldInMillimetres() {
        let size = Size(points: CGSize(width: 72, height: 36))

        #expect(size == Size(millimetresWide: 25.4, high: 12.7))
    }
}
