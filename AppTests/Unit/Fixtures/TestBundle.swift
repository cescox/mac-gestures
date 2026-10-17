import Foundation

extension Bundle {
    /// The bundle these suites are compiled into; `Bundle.main` under `xctest` is the runner.
    static var tests: Bundle { Bundle(for: Anchor.self) }

    private final class Anchor {}
}
