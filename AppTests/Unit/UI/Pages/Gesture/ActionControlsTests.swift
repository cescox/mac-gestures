import Foundation
import Testing

/// What one row shows, as the rule rather than as the drawing. A row holds a state the store
/// cannot: between picking *Key Combination…* and pressing keys nothing is bound, yet the recorder
/// must show. A SwiftUI body is not readable from a test.
@MainActor
@Suite struct ActionControlsTests {
    @Test func aRowNobodyHasSetShowsNoEntry() {
        #expect(ActionControls.offer(bound: nil, picking: nil) == nil)
    }

    @Test func aBoundActionShowsTheEntryThatNamesIt() throws {
        let copy = try #require(KeyCombination("c", .command))
        #expect(ActionControls.offer(bound: .keyCombination(copy), picking: nil)?.id == "copy")
    }

    /// The entry being picked wins while what is stored still needs it: a recorder holding a
    /// combination no entry names is the only thing that can show it.
    @Test func theEntryBeingPickedOutranksWhatIsStored() throws {
        let unusual = try #require(KeyCombination("k", [.control, .option, .command]))
        let shown = ActionControls.offer(bound: .keyCombination(unusual), picking: Action.Kind.keyCombination.rawValue)

        #expect(shown?.id == Action.Kind.keyCombination.rawValue)
        #expect(shown?.asks == .keyCombination)
    }

    /// An entry that names what was recorded takes over at once: ⌘C pressed into the recorder shows
    /// *Copy* immediately.
    @Test func aRecordingAnEntryNamesOutrightShowsThatEntryAtOnce() throws {
        let copy = try #require(KeyCombination("c", .command))
        let shown = ActionControls.offer(bound: .keyCombination(copy), picking: Action.Kind.keyCombination.rawValue)

        #expect(shown?.id == "copy")
        #expect(shown?.asks == nil)
    }

    /// Picked and not yet filled in is not the empty row: the control that will fill it must stay
    /// on screen.
    @Test func anEntryPickedButNotFilledInStillShows() {
        #expect(ActionControls.offer(bound: nil, picking: Action.Kind.openApp.rawValue)?.asks == .openApp)
    }

    /// Run Shortcut… is greyed only while the list is known to be empty: unread is not empty, and
    /// greying during the read would flash.
    @Test func runShortcutIsGreyedOnlyWhileThereAreKnownToBeNoShortcuts() throws {
        func enabled(shortcuts: [String]?) throws -> Bool {
            let entries = ActionControls.groups(shortcuts: shortcuts).flatMap(\.entries)
            return try #require(entries.first { $0.id == Action.Kind.runShortcut.rawValue }).isEnabled
        }

        let none = try enabled(shortcuts: [])
        let some = try enabled(shortcuts: ["Resize Image"])
        let unread = try enabled(shortcuts: nil)

        #expect(none == false)
        #expect(some == true)
        #expect(unread == true)
    }

    @Test func noOtherEntryFollowsTheShortcutsLibrary() {
        let others = ActionControls.groups(shortcuts: []).flatMap(\.entries).filter { $0.id != Action.Kind.runShortcut.rawValue }
        #expect(others.allSatisfy { $0.isEnabled })
    }

    // MARK: What a pick leaves bound

    @Test func pickingAnEntryThatIsTheWholeAnswerBindsIt() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionControls.action(picking: copy, over: nil, holding: nil) == copy.action)
        #expect(ActionControls.action(picking: copy, over: Self.openApp, holding: firefox) == copy.action)
    }

    @Test func pickingADifferentEntryThatNeedsFillingInClearsWhatWasThere() throws {
        let modifier = try #require(OfferedActions.offer(id: Action.Kind.modifier.rawValue))
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionControls.action(picking: modifier, over: Self.openApp, holding: firefox) == nil)
    }

    /// Picking the entry already in force asks for its panel back, not for the row to be cleared;
    /// the entry carries no action of its own.
    @Test func pickingTheEntryAlreadyInForceKeepsWhatItHolds() {
        let firefox = Action.openApp(URL(fileURLWithPath: "/Applications/Firefox.app"))

        #expect(ActionControls.action(picking: Self.openApp, over: Self.openApp, holding: firefox) == firefox)
    }

    @Test func pickingTheEntryAlreadyInForceWithNothingInItChangesNothing() {
        #expect(ActionControls.action(picking: Self.openApp, over: Self.openApp, holding: nil) == nil)
    }

    // MARK: What a pick leaves the row asking

    /// The control a pick puts on the row is keyed on the asking, so an equal one would stay
    /// already answered instead of asking again.
    @Test func rePickingTheEntryInForceGivesANewAsking() throws {
        let first = try #require(ActionControls.Asking(picking: Self.openApp, with: .pointer, after: nil))
        let again = ActionControls.Asking(picking: Self.openApp, with: .pointer, after: first)

        #expect(again?.id == first.id)
        #expect(again != first)
    }

    @Test func anAskingCarriesWhatMadeThePick() {
        #expect(ActionControls.Asking(picking: Self.openApp, with: .keyboard, after: nil)?.input == .keyboard)
    }

    @Test func aPickThatIsTheWholeAnswerClearsTheAsking() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let asking = ActionControls.Asking(picking: Self.openApp, with: .pointer, after: nil)

        #expect(ActionControls.Asking(picking: copy, with: .pointer, after: asking) == nil)
    }

    /// The keyboard stays on the pop-up rather than on the − the + became, where a second
    /// Space would take off what was just picked.
    @Test func aPickThatIsTheWholeAnswerHandsItsInputToThePopUp() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))

        #expect(ActionControls.answeredWith(picking: copy, with: .keyboard) == .keyboard)
        #expect(ActionControls.answeredWith(picking: copy, with: .pointer) == .pointer)
    }

    /// Two controls taking the keyboard at once would leave it with whichever landed last.
    @Test func aPickThatAsksHandsThePopUpNothing() {
        #expect(ActionControls.answeredWith(picking: Self.openApp, with: .keyboard) == nil)
    }

    private static let openApp = OfferedActions.offer(id: Action.Kind.openApp.rawValue)!
}
