import Foundation
import Testing

/// The rules the picker's list has to keep: every entry can be picked, told apart and read back.
@MainActor
@Suite struct OfferedActionsTests {
    @Test func noTwoEntriesShareAnId() {
        let ids = OfferedActions.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyEntryEitherBindsSomethingOrAsksForSomething() {
        for offer in OfferedActions.all {
            #expect(offer.action != nil || offer.asks != nil, "\(offer.id) does neither")
            #expect(offer.action == nil || offer.asks == nil, "\(offer.id) does both")
        }
    }

    @Test func nothingBoundIsNoEntry() {
        #expect(OfferedActions.offer(for: nil) == nil)
    }

    /// A nil from `offer(for:)` may only mean nothing is bound.
    @Test func everyKindOfActionIsNamedBySomeEntry() throws {
        let copy = try #require(KeyCombination("c", .command))
        var kinds: [Action] = [
            .keyCombination(copy),
            .middleClick,
            .runShortcut(name: "Start Recording"),
            .openApp(URL(fileURLWithPath: "/Applications/Calculator.app")),
            .openURL(URL(string: "https://example.com")!),
        ]
        kinds += Action.MediaKey.allCases.map { .mediaKey($0) }
        kinds += Action.ModifierKey.allCases.map { .modifier($0) }
        #expect(Set(kinds.map(\.kind)) == Set(Action.Kind.allCases), "a kind is missing from this list")

        for action in kinds {
            #expect(OfferedActions.offer(for: action) != nil, "\(action) is named by no entry")
        }
    }

    @Test func aStoredPresetIsRecognisedByWhatItSends() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let combination = try #require(KeyCombination("c", .command))

        #expect(OfferedActions.offer(for: copy.action)?.id == "copy")
        #expect(OfferedActions.offer(for: .keyCombination(combination))?.id == "copy")
    }

    /// An action is named as its row shows it: the entry's name, or what was chosen under the
    /// entry. The sheet behind a row macOS is using reads its line from this.
    @Test func everyKindOfActionIsNamedAsItsRowShowsIt() throws {
        let copy = try #require(KeyCombination("c", .command))
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])

        #expect(OfferedActions.name(of: .middleClick) == "Middle Click")
        #expect(OfferedActions.name(of: .mediaKey(.playPause)) == OfferedActions.offer(for: .mediaKey(.playPause))?.name)
        #expect(OfferedActions.name(of: .keyCombination(copy)) == "Copy")
        #expect(OfferedActions.name(of: .keyCombination(unusual)) == unusual.spelled)
        #expect(OfferedActions.name(of: .modifier(.rightOption)) == "Right Option")
        #expect(OfferedActions.name(of: .runShortcut(name: "Lights Off")) == "Lights Off")
        #expect(OfferedActions.name(of: .openApp(URL(fileURLWithPath: "/System/Applications/Calculator.app"))) == "Calculator")
        #expect(OfferedActions.name(of: .openURL(URL(string: "https://example.com")!)) == "https://example.com")
    }

    @Test func aCombinationNoPresetCarriesIsTheCustomEntry() throws {
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])
        let offer = try #require(OfferedActions.offer(for: .keyCombination(unusual)))

        #expect(offer.asks == .keyCombination)
        #expect(offer.id == Action.Kind.keyCombination.rawValue)
    }

    @Test(arguments: [
        (Action.modifier(.rightOption), Action.Kind.modifier),
        (.runShortcut(name: "Start Recording"), .runShortcut),
        (.openApp(URL(fileURLWithPath: "/Applications/Calculator.app")), .openApp),
        (.openURL(URL(string: "https://example.com")!), .openURL),
    ])
    func anActionThatWasFilledInReadsBackAsTheEntryThatFillsIt(
        action: Action, kind: Action.Kind
    ) {
        #expect(OfferedActions.offer(for: action)?.asks == kind)
    }

    @Test func onlyTheEntriesThatSendKeysCarryAKeycap() throws {
        #expect(try #require(OfferedActions.offer(id: "pasteAsText")).combination == "⌥⇧⌘V")
        #expect(try #require(OfferedActions.offer(id: "escape")).combination == "⎋")
        #expect(try #require(OfferedActions.offer(id: "playPause")).combination == "⏯")
        #expect(try #require(OfferedActions.offer(id: "middleClick")).combination == nil)
        #expect(try #require(OfferedActions.offer(id: Action.Kind.keyCombination.rawValue)).combination == nil)
        #expect(OfferedActions.all.allSatisfy { $0.combination != "" })
    }

    @Test func onlyTheFirstGroupGoesWithoutAHeading() {
        let groups = OfferedActions.groups

        #expect(groups.dropFirst().allSatisfy { $0.header?.isEmpty == false })
        #expect(groups.first?.header == nil)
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
