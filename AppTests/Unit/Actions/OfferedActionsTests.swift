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
            #expect(offer.action != nil || offer.detail != nil, "\(offer.id) does neither")
            #expect(offer.action == nil || offer.detail == nil, "\(offer.id) does both")
        }
    }

    @Test func nothingBoundIsNoEntry() {
        #expect(OfferedActions.offer(for: nil) == nil)
    }

    /// A nil from `offer(for:)` may only mean nothing is bound.
    @Test func everyKindOfActionIsNamedBySomeEntry() throws {
        let copy = try #require(KeyCombination("c", .command))
        var kinds: [Action] = [
            .shortcut(copy),
            .middleClick,
            .runShortcut(name: "Start Recording"),
            .openApp(URL(fileURLWithPath: "/Applications/Calculator.app")),
            .openURL(URL(string: "https://example.com")!),
        ]
        kinds += Action.MediaKey.allCases.map { .mediaKey($0) }
        kinds += Action.ModifierKey.allCases.map { .modifier($0) }

        for action in kinds {
            #expect(OfferedActions.offer(for: action) != nil, "\(action) is named by no entry")
        }
    }

    @Test func aStoredPresetIsRecognisedByWhatItSends() throws {
        let copy = try #require(OfferedActions.offer(id: "copy"))
        let combination = try #require(KeyCombination("c", .command))

        #expect(OfferedActions.offer(for: copy.action)?.id == "copy")
        #expect(OfferedActions.offer(for: .shortcut(combination))?.id == "copy")
    }

    @Test func aCombinationNoPresetCarriesIsTheCustomEntry() throws {
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])
        let offer = try #require(OfferedActions.offer(for: .shortcut(unusual)))

        #expect(offer.detail == .shortcut)
        #expect(offer.id == "customShortcut")
    }

    @Test(arguments: [
        (Action.modifier(.rightOption), OfferedActions.Detail.modifier),
        (.runShortcut(name: "Start Recording"), .shortcutName),
        (.openApp(URL(fileURLWithPath: "/Applications/Calculator.app")), .app),
        (.openURL(URL(string: "https://example.com")!), .url),
    ])
    func anActionThatWasFilledInReadsBackAsTheEntryThatFillsIt(
        action: Action, detail: OfferedActions.Detail
    ) {
        #expect(OfferedActions.offer(for: action)?.detail == detail)
    }

    @Test func onlyTheEntriesThatSendKeysCarryAKeycap() throws {
        #expect(try #require(OfferedActions.offer(id: "pasteAsText")).combination == "⌥⇧⌘V")
        #expect(try #require(OfferedActions.offer(id: "escape")).combination == "⎋")
        #expect(try #require(OfferedActions.offer(id: "playPause")).combination == "⏯")
        #expect(try #require(OfferedActions.offer(id: "middleClick")).combination == nil)
        #expect(try #require(OfferedActions.offer(id: "customShortcut")).combination == nil)
        #expect(OfferedActions.all.allSatisfy { $0.combination != "" })
    }

    /// The last group holds the entries that open a further choice, and their ellipsis already says
    /// so.
    @Test func onlyTheLastGroupGoesWithoutAHeading() {
        let groups = OfferedActions.groups

        #expect(groups.dropLast().allSatisfy { $0.header?.isEmpty == false })
        #expect(groups.last?.header == nil)
        #expect(groups.allSatisfy { !$0.offers.isEmpty })
    }

    @Test func theLastGroupIsExactlyTheEntriesThatAskForSomething() {
        let asking = try! #require(OfferedActions.groups.last)

        #expect(asking.offers.allSatisfy { $0.name.hasSuffix("…") })
        #expect(asking.offers.allSatisfy { $0.detail != nil })
        #expect(OfferedActions.all.filter { $0.detail != nil }.count == asking.offers.count)
    }

    // MARK: - What a bound action is called

    /// A preset is named for what it does, not for the keys it sends: Copy, not ⌘C.
    @Test func aPresetIsNamedForWhatItDoes() throws {
        let copy = try #require(KeyCombination("c", .command))

        #expect(OfferedActions.name(for: .shortcut(copy)) == "Copy")
        #expect(OfferedActions.name(for: .mediaKey(.playPause)) == "Play / Pause")
        #expect(OfferedActions.name(for: .middleClick) == "Middle Click")
    }

    @Test func aCombinationNoPresetCarriesIsNamedByItsKeys() {
        let unusual = KeyCombination(key: 40, modifiers: [.control, .option, .command])

        #expect(OfferedActions.name(for: .shortcut(unusual)) == "⌃⌥⌘K")
    }

    /// The application is a system one so that its path exists: `displayName` drops the `.app` only
    /// for a bundle it can find.
    @Test func anActionSomebodyFilledInIsNamedByWhatTheyPutInIt() {
        #expect(OfferedActions.name(for: .modifier(.rightOption)) == "Right Option")
        #expect(OfferedActions.name(for: .runShortcut(name: "Start Recording")) == "Start Recording")
        #expect(OfferedActions.name(
            for: .openApp(URL(fileURLWithPath: "/System/Applications/Calculator.app"))) == "Calculator")
        #expect(OfferedActions.name(
            for: .openURL(URL(string: "https://example.com/deep/link")!)) == "example.com")
    }

    /// Never the picker's wording: *Open an App…* is a question, so a row answering with it would
    /// repeat the question rather than say what was chosen.
    @Test(arguments: [
        Action.shortcut(KeyCombination(key: 40, modifiers: .command)),
        .modifier(.rightOption),
        .runShortcut(name: "Start Recording"),
        .openApp(URL(fileURLWithPath: "/System/Applications/Calculator.app")),
        .openURL(URL(string: "https://example.com")!),
    ])
    func noBoundActionIsNamedWithTheQuestionThatAskedForIt(action: Action) {
        let name = OfferedActions.name(for: action)

        #expect(!name.hasSuffix("…"))
        #expect(!name.isEmpty)
    }
}
