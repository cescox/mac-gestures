import Foundation
import Testing

/// What a gesture's sheet holds while somebody decides. Between picking *Key Combination…* and
/// pressing keys nothing could fire, yet the sheet must still show the recorder; a SwiftUI body is
/// not readable from a test.
@MainActor
@Suite struct DraftTests {
    // MARK: What the Action pop-up shows

    @Test func aGestureWithNothingChosenShowsNoEntry() {
        #expect(MappingSheet.Draft(saved: nil).shown == nil)
    }

    @Test func aSavedActionShowsTheEntryThatNamesIt() throws {
        let copy = try #require(KeyCombination("c", .command))
        #expect(MappingSheet.Draft(saved: .press(.keyCombination(copy))).shown?.id == "copy")
    }

    /// A recorder holding a combination no entry names is the only thing that can show it.
    @Test func theEntryBeingPickedOutranksWhatIsHeld() throws {
        let unusual = try #require(KeyCombination("k", [.control, .option, .command]))
        var draft = MappingSheet.Draft(saved: .press(.keyCombination(unusual)))
        draft.pick(Self.keyCombination, with: .pointer)

        #expect(draft.shown?.id == Action.Kind.keyCombination.rawValue)
        #expect(draft.shown?.asks == .keyCombination)
    }

    @Test func aRecordingAnEntryNamesOutrightShowsThatEntryAtOnce() throws {
        let copy = try #require(KeyCombination("c", .command))
        var draft = MappingSheet.Draft(saved: nil)
        draft.pick(Self.keyCombination, with: .pointer)
        draft.fill(.press(.keyCombination(copy)))

        #expect(draft.shown?.id == "copy")
        #expect(draft.shown?.asks == nil)
    }

    @Test func anEntryPickedButNotFilledInStillShowsAndHoldsNoAction() {
        var draft = MappingSheet.Draft(saved: nil)
        draft.pick(Self.openApp, with: .pointer)

        #expect(draft.shown?.asks == .openApp)
        #expect(draft.action == nil)
    }

    // MARK: What a pick leaves

    @Test func pickingAnEntryThatIsTheWholeAnswerIsTheAction() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        var fresh = MappingSheet.Draft(saved: nil)
        var over = MappingSheet.Draft(saved: Self.firefox)

        fresh.pick(copy, with: .pointer)
        over.pick(copy, with: .pointer)

        #expect(fresh.action == copy.action)
        #expect(over.action == copy.action)
    }

    @Test func pickingADifferentEntryThatNeedsFillingInClearsWhatWasThere() throws {
        let modifier = try #require(OfferedActions.offer(id: Action.Kind.modifier.rawValue))
        var draft = MappingSheet.Draft(saved: Self.firefox)
        draft.pick(modifier, with: .pointer)

        #expect(draft.action == nil)
    }

    /// The entry carries no action of its own, so taking it as the action would throw the
    /// application away.
    @Test func pickingTheEntryAlreadyInForceKeepsWhatItHolds() {
        var draft = MappingSheet.Draft(saved: Self.firefox)
        draft.pick(Self.openApp, with: .pointer)

        #expect(draft.action == Self.firefox)
    }

    @Test func pickingTheEntryAlreadyInForceWithNothingInItChangesNothing() {
        var draft = MappingSheet.Draft(saved: nil)
        draft.pick(Self.openApp, with: .pointer)
        draft.pick(Self.openApp, with: .pointer)

        #expect(draft.action == nil)
    }

    // MARK: What a pick leaves the sheet asking

    /// The control the pick puts there is keyed on the asking, so an equal one would leave it
    /// sitting already answered.
    @Test func rePickingTheEntryInForceGivesANewAsking() throws {
        var draft = MappingSheet.Draft(saved: Self.firefox)
        draft.pick(Self.openApp, with: .pointer)
        let first = try #require(draft.asking)
        draft.pick(Self.openApp, with: .pointer)

        #expect(draft.asking?.id == first.id)
        #expect(draft.asking != first)
    }

    @Test func anAskingCarriesWhatMadeThePick() {
        var draft = MappingSheet.Draft(saved: nil)
        draft.pick(Self.openApp, with: .keyboard)

        #expect(draft.asking?.input == .keyboard)
    }

    @Test func aSheetOpenedOnASavedActionAsksNothing() {
        #expect(MappingSheet.Draft(saved: Self.firefox).asking == nil)
    }

    @Test func aPickThatIsTheWholeAnswerClearsTheAsking() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        var draft = MappingSheet.Draft(saved: nil)
        draft.pick(Self.openApp, with: .pointer)
        draft.pick(copy, with: .pointer)

        #expect(draft.asking == nil)
    }

    private static let openApp = OfferedActions.offer(id: Action.Kind.openApp.rawValue)!
    private static let keyCombination = OfferedActions.offer(id: Action.Kind.keyCombination.rawValue)!
    private static let firefox = Action.launch(.app(URL(fileURLWithPath: "/Applications/Firefox.app")))
}
