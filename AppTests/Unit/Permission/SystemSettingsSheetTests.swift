import CoreGraphics
import Testing

/// Which of macOS 27.3's sheets System Settings shows, told from its windows' sizes alone, which
/// the app can read without any permission. The sizes are those measured on 27.3 in English.
@Suite struct SystemSettingsSheetTests {
    private let pane = CGRect(x: 611, y: 133, width: 740, height: 812)

    private func window(_ width: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: 711, y: 300, width: width, height: height)
    }

    @Test func thePaneAloneShowsNoSheet() {
        #expect(SystemSettingsSheet(among: [pane]) == nil)
    }

    @Test func noWindowShowsNoSheet() {
        #expect(SystemSettingsSheet(among: []) == nil)
    }

    @Test func theSheetOfThreeButtonsIsWideAndShort() {
        #expect(SystemSettingsSheet(among: [pane, window(540, 338)]) == .overrideChoice)
    }

    /// The person can make System Settings short or tall; its sheets keep their own size.
    @Test func theWindowsHeightDoesNotMatter() {
        let short = CGRect(x: 611, y: 133, width: 740, height: 480)
        let tall = CGRect(x: 611, y: 133, width: 740, height: 1200)

        #expect(SystemSettingsSheet(among: [short, window(540, 338)]) == .overrideChoice)
        #expect(SystemSettingsSheet(among: [short, window(540, 712)]) == .warnings)
        #expect(SystemSettingsSheet(among: [tall, window(540, 681)]) == .warnings)
    }

    /// Its height differs from one showing to the next.
    @Test(arguments: [681, 712, 791] as [CGFloat])
    func theWarningsAreAsWideAndTall(height: CGFloat) {
        #expect(SystemSettingsSheet(among: [pane, window(540, height)]) == .warnings)
    }

    /// Both choosing apps after Choose Apps and the ⓘ of an app granted that way.
    @Test(arguments: [259, 267] as [CGFloat])
    func theListOfChosenAppsIsNarrower(height: CGFloat) {
        #expect(SystemSettingsSheet(among: [pane, window(460, height)]) == .chosenApps)
    }

    @Test func aConfirmationAloneIsNarrowest() {
        #expect(SystemSettingsSheet(among: [pane, window(260, 321)]) == .confirmation)
    }

    /// Touch ID over the warnings is still the warnings' moment.
    @Test func aConfirmationOverASheetIsThatSheet() {
        #expect(
            SystemSettingsSheet(among: [pane, window(540, 712), window(260, 321)]) == .warnings)
    }

    @Test func theOrderOfTheWindowsDoesNotMatter() {
        #expect(SystemSettingsSheet(among: [window(540, 338), pane]) == .overrideChoice)
    }

    /// Never guessed: a sheet a later macOS draws differently is told apart as unknown.
    @Test func aSheetOfAnotherWidthIsUnknown() {
        #expect(SystemSettingsSheet(among: [pane, window(620, 400)]) == .unknown)
    }
}
