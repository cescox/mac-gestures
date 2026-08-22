import Foundation
import Testing

/// The catalog's plural rule for a tap count. A missing table answers "1 Taps" while every other
/// count reads right, so only the singular is asserted. `Taps.label` is not called: it reads
/// `Bundle.main`.
@Suite struct TapsTests {
    @Test func oneTapReadsAsOneTapRatherThanOneTaps() {
        let catalogue = Bundle(for: BundleAnchor.self)
        #expect(String(localized: "\(1) Taps", bundle: catalogue) == "1 Tap")
    }

    private final class BundleAnchor: NSObject {}
}
