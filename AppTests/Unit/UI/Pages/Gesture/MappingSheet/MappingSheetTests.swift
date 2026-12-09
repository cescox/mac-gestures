import Foundation
import Testing

/// What a gesture's sheet lists, says and lets finish; a SwiftUI body is not readable from a test.
/// The state it holds while somebody decides is `DraftTests`'.
@MainActor
@Suite struct MappingSheetTests {
    // MARK: The list

    /// Not greyed while the list is still being read: unread is not empty, and greying for the
    /// moment the process takes would flash.
    @Test func runShortcutIsGreyedOnlyWhileThereAreKnownToBeNoShortcuts() throws {
        func enabled(shortcuts: [String]?) throws -> Bool {
            let entries = MappingSheet.groups(shortcuts: shortcuts).flatMap(\.entries)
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
        let others = MappingSheet.groups(shortcuts: []).flatMap(\.entries).filter { $0.id != Action.Kind.runShortcut.rawValue }
        #expect(others.allSatisfy { $0.isEnabled })
    }

    @Test func onlyTheEntriesThatSendKeysCarryAKeycap() throws {
        let entries = MappingSheet.groups(shortcuts: nil).flatMap(\.entries)
        func keycap(_ id: String) throws -> String? { try #require(entries.first { $0.id == id }).keycap }
        #expect(try keycap("pasteAsText") == "⌥⇧⌘V")
        #expect(try keycap("escape") == "⎋")
        #expect(try keycap("playPause") == "⏯")
        #expect(try keycap("middleClick") == nil)
        #expect(try keycap(Action.Kind.keyCombination.rawValue) == nil)
        #expect(entries.allSatisfy { $0.keycap != "" })
    }

    /// Keys wear their keycap instead, and an app its own icon, so neither kind's entry has one.
    @Test func anEntryWearsTheFaceItsRowWould() throws {
        let entries = MappingSheet.groups(shortcuts: nil).flatMap(\.entries)
        func icon(_ id: String) throws -> ActionIcon? {
            try #require(entries.first { $0.id == id }).icon
        }

        #expect(try icon("middleClick") == .symbol("computermouse"))
        #expect(try icon(KeyOrButton.MediaKey.mute.rawValue) == .symbol("speaker.slash"))
        #expect(try icon(KeyOrButton.MediaKey.volumeUp.rawValue) == .symbol("speaker.wave.3"))
        #expect(try icon(KeyOrButton.MediaKey.volumeDown.rawValue) == .symbol("speaker.wave.1"))
        #expect(try icon(Action.Kind.openURL.rawValue) == .symbol("globe"))
        #expect(try icon(Action.Kind.runShortcut.rawValue) == ActionIcon(of: .launch(.shortcut(name: "Any"))))
        #expect(try icon(Action.Kind.openApp.rawValue) == nil)
        #expect(try icon("copy") == nil)
    }

    @Test func anEntryIsSpokenAsItsRowWouldBe() throws {
        let entries = MappingSheet.groups(shortcuts: nil).flatMap(\.entries)
        for offer in OfferedActions.groups.flatMap(\.offers) {
            guard let action = offer.action else { continue }
            let entry = try #require(entries.first { $0.id == offer.id })
            #expect(entry.spoken == ActionLabel.spoken(action), "\(offer.id)")
        }
    }

    /// An address edited into something that is not one no longer answers, and Done must not store
    /// the last one that did.
    @Test func anAnswerTakenBackLeavesNothingForDone() throws {
        let saved = Action.launch(.webAddress(try #require(URL(string: "https://apple.com"))))
        var draft = MappingSheet.Draft(saved: saved)
        draft.fill(nil)

        #expect(draft.action == nil)
        #expect(draft.shown?.id == Action.Kind.openURL.rawValue)
        #expect(MappingSheet.caption(draft) == "Type the URL to open.")
    }

    // MARK: The line under the form

    @Test func aPresetNamesItsKeysAndARecordingSaysHowToChangeThem() throws {
        let copy = try #require(KeyCombination("c", .command))
        let unusual = try #require(KeyCombination("k", [.control, .option, .command]))

        #expect(MappingSheet.caption(MappingSheet.Draft(saved: .press(.keyCombination(copy)))).contains("⌘C"))
        #expect(MappingSheet.caption(MappingSheet.Draft(saved: .press(.keyCombination(unusual)))).contains("click the keys"))
    }

    @Test func doneNeedsAnActionThatCanRun() {
        let gone = Action.launch(.app(URL(fileURLWithPath: "/Applications/Gone Away.app")))
        let resize = Action.launch(.shortcut(name: "Resize Image"))

        #expect(!MappingSheet.canFinish(MappingSheet.Draft(saved: nil), shortcuts: nil))
        #expect(!MappingSheet.canFinish(MappingSheet.Draft(saved: gone), shortcuts: nil))
        #expect(!MappingSheet.canFinish(MappingSheet.Draft(saved: resize), shortcuts: ["Crop"]))
        #expect(MappingSheet.canFinish(MappingSheet.Draft(saved: resize), shortcuts: nil))
        #expect(MappingSheet.canFinish(MappingSheet.Draft(saved: resize), shortcuts: ["Resize Image"]))
    }

    /// A preset such as Lock Screen is macOS's to handle, not the app in front's.
    @Test func aKeysLineDoesNotPromiseWhereTheyLand() throws {
        let copy = try #require(KeyCombination("c", .command))
        let unusual = try #require(KeyCombination("k", [.control, .option, .command]))

        #expect(MappingSheet.caption(MappingSheet.Draft(saved: .press(.keyCombination(copy)))) == "Presses ⌘C.")
        #expect(!MappingSheet.caption(MappingSheet.Draft(saved: .press(.keyCombination(unusual)))).contains("app"))
    }

    @Test func aMissingAppOrShortcutSaysSo() {
        let gone = Action.launch(.app(URL(fileURLWithPath: "/Applications/Gone Away.app")))
        let resize = Action.launch(.shortcut(name: "Resize Image"))

        #expect(MappingSheet.caption(MappingSheet.Draft(saved: gone)).hasPrefix("This app is no longer on this Mac."))
        #expect(MappingSheet.caption(MappingSheet.Draft(saved: resize), shortcuts: ["Crop"])
            .hasPrefix("This shortcut is no longer in your Shortcuts library."))
        #expect(MappingSheet.caption(MappingSheet.Draft(saved: resize), shortcuts: nil)
            == "Runs the shortcut from your Shortcuts library.")
    }

    @Test func anUnfinishedDraftSaysWhatToDoNext() {
        var draft = MappingSheet.Draft(saved: nil)
        let nothing = MappingSheet.caption(draft)
        draft.pick(Self.openApp, with: .pointer)

        #expect(nothing.hasPrefix("Choose what happens"))
        #expect(MappingSheet.caption(draft) == "Choose the app to open.")
    }

    /// Removing is part of the draft, as any other change: Done takes the action off, Cancel
    /// keeps it, and nothing asks first.
    @Test func removingLeavesDoneToTakeTheActionOff() {
        var draft = MappingSheet.Draft(saved: .middleClick)

        draft.remove()

        #expect(draft.action == nil)
        #expect(MappingSheet.canFinish(draft, shortcuts: nil))
        #expect(MappingSheet.caption(draft) == "Done removes the action from this gesture.")
    }

    @Test func pickingAfterRemovingIsAnUnfinishedDraft() {
        var draft = MappingSheet.Draft(saved: .middleClick)
        draft.remove()

        draft.pick(Self.openApp, with: .pointer)

        #expect(!MappingSheet.canFinish(draft, shortcuts: nil))
        #expect(MappingSheet.caption(draft) == "Choose the app to open.")
    }

    private static let openApp = OfferedActions.offer(id: Action.Kind.openApp.rawValue)!
}
