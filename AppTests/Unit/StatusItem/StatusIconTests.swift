import Foundation
import Testing

/// What the menu bar icon says in each state, and what the drawn icon promises in every one.
///
/// The drawing tests ask only what nothing else would notice breaking: that it is a template,
/// one size, and three situations drawn as three pictures.
@MainActor
@Suite struct StatusIconTests {
    @Test func onAndAllowedIsTheOnlySituationDrawnAtFullStrength() {
        #expect(StatusItem.situation(isOn: true, denial: nil) == .watching)
    }

    @Test func switchedOffWithNothingElseWrongWearsTheSlash() {
        #expect(StatusItem.situation(isOn: false, denial: nil) == .switchedOff)
    }

    /// This process keeps a revoked permission until it quits, so the icon reports the permission,
    /// not the switch: nobody is handed a fix that fails at the next launch.
    @Test func aDenialOutranksTheSwitchWhicheverDenialItIs() {
        #expect(StatusItem.situation(isOn: false, denial: .notAllowed) == .denied)
        #expect(StatusItem.situation(isOn: false, denial: .turnedOff) == .denied)
        #expect(StatusItem.situation(isOn: true, denial: .notAllowed) == .denied)
        #expect(StatusItem.situation(isOn: true, denial: .turnedOff) == .denied)
    }

    // MARK: - What it says aloud

    /// `xctest`'s name rather than the app's, since this bundle is hosted by nothing.
    private static let name = Bundle.main.name

    @Test func aWorkingAppSaysOnlyItsName() {
        #expect(StatusItem.spoken(isOn: true, denial: nil) == Bundle.main.name)
    }

    /// Never allowed, the app sees nothing; turned off after a grant, it works until it quits, so
    /// a line claiming it cannot see taps would be false in the second case.
    @Test func eachDenialSaysWhichOneItIs() {
        let notAllowed = StatusItem.spoken(isOn: true, denial: .notAllowed)
        let turnedOff = StatusItem.spoken(isOn: true, denial: .turnedOff)

        #expect(notAllowed.contains(InputMonitoring.Denial.notAllowed.words))
        #expect(turnedOff.contains(InputMonitoring.Denial.turnedOff.words))
        #expect(notAllowed != turnedOff)
    }

    @Test func noTwoStatesAreHeardTheSame() {
        let heard = [
            StatusItem.spoken(isOn: true, denial: nil),
            StatusItem.spoken(isOn: false, denial: nil),
            StatusItem.spoken(isOn: true, denial: .notAllowed),
            StatusItem.spoken(isOn: true, denial: .turnedOff),
        ]
        #expect(Set(heard).count == heard.count)
    }

    @Test func aDenialIsStillSpokenWhileTheAppIsSwitchedOff() {
        #expect(
            StatusItem.spoken(isOn: false, denial: .notAllowed)
                .contains(InputMonitoring.Denial.notAllowed.words))
    }

    // MARK: - What the drawing promises

    /// Without this the icon keeps the colours it was composed in: the fade is alpha so that it
    /// survives templating, and would turn into a grey matching nothing around it.
    @Test func everyIconIsATemplate() {
        for situation in Self.situations {
            #expect(StatusItem.icon(for: situation).isTemplate)
        }
    }

    @Test func everySituationIsDrawnAtTheSameSize() {
        let sizes = Set(Self.situations.map { StatusItem.icon(for: $0).size.debugDescription })
        #expect(sizes.count == 1)
    }

    /// Compared against each other, not a stored image. Catches a mark that silently stopped
    /// drawing: the icon would still be the right size and a template.
    @Test func eachSituationIsADifferentPicture() throws {
        let drawn = try Self.situations.map {
            try #require(StatusItem.icon(for: $0).tiffRepresentation)
        }
        #expect(Set(drawn).count == drawn.count)
    }

    private static let situations: [StatusItem.Situation] = [.watching, .switchedOff, .denied]
}
