import Foundation
import Testing

/// What the menu bar icon says in each state, and what the drawn icon promises in every one.
///
/// The drawing tests ask only what nothing else would notice breaking: that it is a template,
/// one size, and three situations drawn as three pictures.
@MainActor
@Suite struct StatusIconTests {
    @Test func onAndAllowedIsTheOnlySituationDrawnAtFullStrength() {
        #expect(StatusItem.situation(isOn: true, isTrusted: true) == .watching)
    }

    @Test func switchedOffWithNothingElseWrongWearsTheSlash() {
        #expect(StatusItem.situation(isOn: false, isTrusted: true) == .switchedOff)
    }

    @Test func aDenialOutranksTheSwitch() {
        #expect(StatusItem.situation(isOn: false, isTrusted: false) == .denied)
        #expect(StatusItem.situation(isOn: true, isTrusted: false) == .denied)
    }

    // MARK: - What it says aloud

    /// `xctest`'s name rather than the app's, since this bundle is hosted by nothing.
    private static let name = Bundle.main.name

    @Test func aWorkingAppSaysOnlyItsName() {
        #expect(StatusItem.spoken(isOn: true, isTrusted: true) == Bundle.main.name)
    }

    @Test func aDenialIsNamedRatherThanMerelyMarked() {
        #expect(StatusItem.spoken(isOn: true, isTrusted: false)
            .contains(AccessibilityPermission.trouble))
    }

    @Test func noTwoStatesAreHeardTheSame() {
        let heard = [
            StatusItem.spoken(isOn: true, isTrusted: true),
            StatusItem.spoken(isOn: false, isTrusted: true),
            StatusItem.spoken(isOn: true, isTrusted: false),
        ]
        #expect(Set(heard).count == heard.count)
    }

    @Test func aDenialIsStillSpokenWhileTheAppIsSwitchedOff() {
        #expect(
            StatusItem.spoken(isOn: false, isTrusted: false)
                .contains(AccessibilityPermission.trouble))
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
