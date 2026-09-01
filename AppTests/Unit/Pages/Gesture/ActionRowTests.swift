import Foundation
import Testing

/// What one row shows, as the rule rather than as the drawing. A row holds a state the store
/// cannot: between picking *Custom Shortcut…* and pressing keys nothing is bound, yet the recorder
/// must show. A SwiftUI body is not readable from a test.
@MainActor
@Suite struct ActionRowTests {
    @Test func aRowNobodyHasSetShowsNoEntry() {
        #expect(ActionRow.offer(bound: nil, picking: nil) == nil)
    }

    @Test func aBoundActionShowsTheEntryThatNamesIt() throws {
        let copy = try #require(KeyCombination("c", .command))
        #expect(ActionRow.offer(bound: .shortcut(copy), picking: nil)?.id == "copy")
    }

    /// The entry being picked wins while there is one, so a recorder is not pulled off the row when
    /// the keys pressed into it spell a preset.
    @Test func theEntryBeingPickedOutranksWhatIsStored() throws {
        let copy = try #require(KeyCombination("c", .command))
        let shown = ActionRow.offer(bound: .shortcut(copy), picking: "customShortcut")

        #expect(shown?.id == "customShortcut")
        #expect(shown?.detail == .shortcut)
    }

    /// Picked and not yet filled in is not the empty row: the control that will fill it must stay
    /// on screen.
    @Test func anEntryPickedButNotFilledInStillShows() {
        #expect(ActionRow.offer(bound: nil, picking: "openApp")?.detail == .app)
    }

    // MARK: What a pick leaves bound

    @Test func pickingAnEntryThatIsTheWholeAnswerBindsIt() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionRow.action(picking: copy, over: nil, holding: nil) == copy.action)
        #expect(ActionRow.action(picking: copy, over: Self.openApp, holding: firefox) == copy.action)
    }

    @Test func pickingADifferentEntryThatNeedsFillingInClearsWhatWasThere() throws {
        let modifier = try #require(OfferedActions.offer(id: "modifierKey"))
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionRow.action(picking: modifier, over: Self.openApp, holding: firefox) == nil)
    }

    /// Picking the entry already in force asks for its panel back, not for the row to be cleared;
    /// the entry carries no action of its own.
    @Test func pickingTheEntryAlreadyInForceKeepsWhatItHolds() {
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionRow.action(picking: Self.openApp, over: Self.openApp, holding: firefox) == firefox)
    }

    @Test func pickingTheEntryAlreadyInForceWithNothingInItChangesNothing() {
        #expect(ActionRow.action(picking: Self.openApp, over: Self.openApp, holding: nil) == nil)
    }

    private static let openApp = OfferedActions.offer(id: "openApp")!
}
