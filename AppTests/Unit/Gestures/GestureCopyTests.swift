import Foundation
import Testing

/// The string catalog's plural rules. A missing table answers "1 Taps" while every other count
/// reads right, so only the singular is asserted. `name` is not called: it reads `Bundle.main`.
@Suite struct GestureCopyTests {
    @Test func oneFingerReadsAsOneFingerRatherThanOneFingers() {
        #expect(String(localized: "\(1) Fingers", bundle: .tests) == "1 Finger")
    }

    @Test func oneTapReadsAsOneTapRatherThanOneTaps() {
        #expect(String(localized: "\(1) Taps", bundle: .tests) == "1 Tap")
    }
}
