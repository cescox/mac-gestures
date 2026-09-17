import struct Recognition.Thresholds

/// One of Tap Tuning's two surfaces as the settings it shows.
/// What it shows is what its Restore Defaults puts back and what greys that button, so both read
/// one group.
struct ThresholdGroup {
    let sliders: [TapThreshold]
    let switches: [TapSwitch]

    /// Set on the page itself: each is a preference you can state before anything goes wrong.
    static let onThePage = ThresholdGroup(
        sliders: [.multiTapInterval], switches: [.multiTap, .palmGuard]
    )

    /// Behind *Advanced*: each answers a tap that did not come out as meant.
    static let advanced = ThresholdGroup(
        sliders: AdvancedThresholds.aboutTheTap + AdvancedThresholds.aboutThePalm, switches: []
    )

    func restoreDefaults(in thresholds: inout Thresholds) {
        for slider in sliders { slider.restoreDefault(in: &thresholds) }
        for toggle in switches { toggle.restoreDefault(in: &thresholds) }
    }

    func allAreShipped(in thresholds: Thresholds) -> Bool {
        sliders.allSatisfy { $0.isShipped(in: thresholds) }
            && switches.allSatisfy { $0.isShipped(in: thresholds) }
    }
}
