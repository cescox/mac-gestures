import Foundation
import Testing

/// The rules the picker's list has to keep: every entry can be picked, told apart and read back.
@MainActor
@Suite struct OfferedActionsTests {
    @Test func noTwoEntriesShareAnId() {
        let ids = OfferedActions.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func nothingBoundIsNoEntry() {
        #expect(OfferedActions.offer(for: nil) == nil)
    }

    /// A nil from `offer(for:)` may only mean nothing is bound.
    @Test func everyKindOfActionIsNamedBySomeEntry() throws {
        let copy = try #require(KeyCombination("c", .command))
        var kinds: [Action] = [
            .press(.keyCombination(copy)),
            .middleClick,
            .launch(.shortcut(name: "Start Recording")),
            .launch(.app(URL(fileURLWithPath: "/Applications/Calculator.app"))),
            .launch(.webAddress(URL(string: "https://example.com")!)),
        ]
        kinds += KeyOrButton.MediaKey.allCases.map { .press(.mediaKey($0)) }
        kinds += KeyOrButton.ModifierKey.allCases.map { .press(.modifier($0)) }
        #expect(Set(kinds.map(\.kind)) == Set(Action.Kind.allCases), "a kind is missing from this list")

        for action in kinds {
            #expect(OfferedActions.offer(for: action) != nil, "\(action) is named by no entry")
        }
    }

    @Test func aStoredPresetIsRecognisedByWhatItSends() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let combination = try #require(KeyCombination("c", .command))

        #expect(OfferedActions.offer(for: copy.action)?.id == "copy")
        #expect(OfferedActions.offer(for: .press(.keyCombination(combination)))?.id == "copy")
    }

    @Test func aCombinationNoPresetCarriesIsTheCustomEntry() throws {
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])
        let offer = try #require(OfferedActions.offer(for: .press(.keyCombination(unusual))))

        #expect(offer.asks == .keyCombination)
        #expect(offer.id == Action.Kind.keyCombination.rawValue)
    }

    @Test(arguments: [
        (Action.press(.modifier(.rightOption)), Action.Kind.modifier),
        (.launch(.shortcut(name: "Start Recording")), .runShortcut),
        (.launch(.app(URL(fileURLWithPath: "/Applications/Calculator.app"))), .openApp),
        (.launch(.webAddress(URL(string: "https://example.com")!)), .openURL),
    ])
    func anActionThatWasFilledInReadsBackAsTheEntryThatFillsIt(
        action: Action, kind: Action.Kind
    ) {
        #expect(OfferedActions.offer(for: action)?.asks == kind)
    }

    @Test func onlyTheFirstGroupGoesWithoutAHeading() {
        let groups = OfferedActions.groups

        #expect(groups.dropFirst().allSatisfy { $0.title?.isEmpty == false })
        #expect(groups.first?.title == nil)
        #expect(groups.allSatisfy { !$0.offers.isEmpty })
    }

    /// An empty row pops the list from its top, so the first lines are the ones under the pointer.
    @Test func theFirstGroupIsExactlyTheEntriesThatAskForSomething() {
        let asking = try! #require(OfferedActions.groups.first)

        #expect(asking.offers.map(\.asks) == [.keyCombination, .modifier, .openApp, .openURL, .runShortcut])
        #expect(asking.offers.allSatisfy { $0.id == $0.asks?.rawValue })
        #expect(asking.offers.allSatisfy { $0.name.hasSuffix("…") })
        #expect(asking.offers.allSatisfy { $0.asks != nil })
        #expect(OfferedActions.all.filter { $0.asks != nil }.count == asking.offers.count)
    }

    /// Middle Click is a mouse button, so it sits before the keystroke groups.
    @Test func theOnePresetThatSendsNoKeysFollowsTheEntriesThatAsk() {
        let groups = OfferedActions.groups

        #expect(groups[1].offers.map(\.action) == [.middleClick])
        #expect(groups.dropFirst(2).allSatisfy { group in group.offers.allSatisfy { $0.action != .middleClick } })
    }
}
