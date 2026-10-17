import Foundation
import Testing

@Suite struct ActionTests {
    /// Missing is known, never guessed: an unread Shortcuts library calls none missing.
    @Test func anActionIsMissingOnlyWhereThatIsKnown() {
        let gone = Action.launch(.app(URL(fileURLWithPath: "/Applications/Gone Away.app")))
        let calendar = Action.launch(.app(URL(fileURLWithPath: "/System/Applications/Calendar.app")))
        let resize = Action.launch(.shortcut(name: "Resize Image"))

        #expect(gone.isMissing(shortcuts: nil))
        #expect(!calendar.isMissing(shortcuts: nil))
        #expect(!resize.isMissing(shortcuts: nil))
        #expect(!resize.isMissing(shortcuts: ["Resize Image"]))
        #expect(resize.isMissing(shortcuts: ["Crop"]))
        #expect(resize.isMissing(shortcuts: []))
    }
}
