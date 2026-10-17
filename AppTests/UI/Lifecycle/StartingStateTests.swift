import XCTest

/// That the state a test asks for is the state the app starts in, which every other UI test
/// rests on.
@MainActor
final class StartingStateTests: UITestCase {
    /// Off is the only direction that proves anything: on is the default and reads the same whether
    /// heard or ignored.
    func testAStatedStartingStateOutranksWhatThisMacHasStored() {
        let app = XCUIApplication.launched(switchedOn: false)

        XCTAssertEqual(app.stateLine(), DebugSummaryCopy.off, "the app ignored the state the test asked it to start in")
    }
}
