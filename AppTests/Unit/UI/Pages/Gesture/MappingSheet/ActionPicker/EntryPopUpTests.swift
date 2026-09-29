import AppKit
import Testing

/// AppKit's pop-up owning the real list: what it draws, how it is spoken, and how it opens as a
/// pick asks. The keyboard and VoiceOver rules are invisible to a mouse user.
@MainActor @Suite struct EntryPopUpTests {
    /// Every way of opening a pop-up (click, Space, arrows, VoiceOver) is AppKit's and opens the
    /// button's own menu; a list popped beside it by hand left each of those routes opening the
    /// wrong one.
    @Test func theListIsTheButtonsOwnMenu() {
        let button = Self.button()
        #expect(button.menu === Self.list(of: button))
        #expect(Self.chosen(in: button) == "copy")
    }

    @Test func theListIsBuiltForTheButtonsAppearance() {
        let button = Self.button()
        let dark = NSAppearance(named: .darkAqua)!
        button.appearance = dark
        button.viewDidChangeEffectiveAppearance()

        #expect(button.menu === button.entries.menu(under: dark))
        #expect(button.menu !== Self.list(of: button))
    }

    /// A pop-up is read as description, then role, then value: labelling the button as well says
    /// the name twice. A stock pop-up answers `value "Copy, ⌘C"` and no description.
    @Test func theEntryOnShowIsSpokenAsWordsAndSaidOnce() {
        let button = Self.button()

        #expect(button.selectedItem?.accessibilityLabel() == "Copy, ⌘C")
        #expect(button.accessibilityLabel() == nil)
    }

    @Test func theTitleCarriesTheKeycapWithoutTheListsColumn() {
        let button = Self.button()
        let title = Self.title(of: button)

        #expect(title.string.hasPrefix("Copy"))
        #expect(title.string.contains("\u{fffc}"), "no keycap in the title")
        #expect(!title.string.contains("\t"), "the list's column came with the title")
        let spacer = title.string.count - 2
        #expect(Self.width(of: title, at: spacer) == ActionLabel.faceGap,
                "the gap before the keycap is the row's, not three spaces'")
    }

    @Test func anIconLeadsTheTitle() {
        var mouse = ActionPicker.Entry(id: "middleClick", name: "Middle Click", keycap: nil)
        mouse.icon = .symbol("computermouse")
        let button = Self.button([ActionPicker.Group(header: nil, entries: [mouse])])
        button.show("middleClick")

        let title = Self.title(of: button)
        #expect(title.string == "\u{fffc}\u{fffc}Middle Click", "the icon, a spacer, the name")
        #expect(Self.width(of: title, at: 1) == ActionLabel.faceGap, "the gap after the icon is the row's, not a space's")
    }

    @Test func theTitleDropsTheListsEllipsis() {
        var openApp = ActionPicker.Entry(id: "openApp", name: "Open App…", keycap: nil)
        openApp.asks = true
        let button = Self.button([ActionPicker.Group(header: nil, entries: [openApp])])
        button.show("openApp")

        #expect(Self.title(of: button).string == "Open App")
        #expect(Self.list(of: button).items.first?.title == "Open App…")
    }

    @Test func aNameEndingInAnEllipsisKeepsItUnlessTheEntryAsks() {
        let share = ActionPicker.Entry(id: "Share…", name: "Share…", keycap: nil)
        let button = Self.button([ActionPicker.Group(header: nil, entries: [share])])
        button.show("Share…")

        #expect(Self.title(of: button).string == "Share…")
    }

    /// The cell draws the title from its own paragraph style, so that is where the rule lives.
    @Test func aCappedControlCutsALongNameInTheMiddle() {
        func cut(_ button: EntryPopUp) -> NSLineBreakMode? {
            let title = Self.title(of: button)
            return (title.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?.lineBreakMode
        }
        let button = Self.button()
        #expect(cut(button) != .byTruncatingMiddle)

        button.isCapped = true
        #expect(cut(button) == .byTruncatingMiddle)
    }

    @Test func theTitleKeepsTheIconWhenItDropsTheEllipsis() {
        var globe = ActionPicker.Entry(id: "openURL", name: "Open URL…", keycap: nil)
        globe.icon = .symbol("globe")
        globe.asks = true
        let button = Self.button([ActionPicker.Group(header: nil, entries: [globe])])
        button.show("openURL")

        #expect(Self.title(of: button).string == "\u{fffc}\u{fffc}Open URL")
    }

    @Test func anUnknownSelectionDrawsNothing() {
        let button = Self.button()
        button.show("no-such-entry")

        #expect(button.shownID == "no-such-entry")
        #expect(Self.title(of: button).length == 0)
        #expect(Self.list(of: button).items.filter { $0.representedObject is String }.allSatisfy { $0.state == .off })
    }

    /// AppKit draws a title only for an item it has selected, so the prompt stands on an item of
    /// its own, which the list never shows.
    @Test func aSelectionNoEntryCarriesDrawsThePrompt() {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("")

        #expect(Self.title(of: button).string == "Choose…")
        #expect(button.selectedItem?.isHidden == true)
        #expect(button.selectedItem?.accessibilityLabel() == "Choose…")
    }

    /// AppKit skips the title of a hidden selected item when it draws from the list. Read from the
    /// drawing: the title's part of the control has ink in it.
    @Test func thePromptIsDrawn() throws {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("")

        let prompt = try Self.inkInTitle(of: button)
        let entry = try Self.inkInTitle(of: Self.button())

        #expect(entry > 0, "the reading finds no ink even in an entry's title")
        #expect(prompt > 0, "the prompt was not drawn")
    }

    /// AppKit hands the cell a frame for the chosen item's own title, and after a pick it fell
    /// short: *Cut ⌘X* drawn as *Cut…*. Read from the drawing: the ink reaches as far right as the
    /// title's width says.
    @Test func aPickedTitleIsDrawnWhole() throws {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("")
        let pasteAsText = try #require(Self.item("paste-text", in: Self.list(of: button)))
        button.entries.picked(pasteAsText)

        // Within the keycap's own inset, since its tile is faint at the edge; a truncated title
        // falls short by a keycap's width and more.
        let drawnTo = try Self.inkReach(of: button)
        let wanted = EntryPopUp.TitleCell.titleInsets.left + Self.title(of: button).size().width
        #expect(drawnTo >= wanted - 8, "the title stops at \(drawnTo) of \(wanted)")
    }

    /// The width is measured once per title, so whatever changes the title must measure it again.
    @Test func aNewPromptIsDrawnAndMeasured() {
        let button = Self.button()
        button.prompt = "Add"
        button.show("")
        let short = button.intrinsicContentSize.width

        button.prompt = "Add an Action to This Gesture"

        #expect(Self.title(of: button).string == "Add an Action to This Gesture")
        #expect(button.intrinsicContentSize.width > short, "the width stayed at the old prompt's")
    }

    @Test func anEntryOnShowOutranksThePrompt() {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("mute")

        #expect(Self.title(of: button).string == "Mute")
        #expect(Self.chosen(in: button) == "mute")
    }

    /// It is asked again on every render, and a menu that reopened on each could never be
    /// dismissed. Asked before it is in a window it waits for one, as no later render is promised.
    /// Asynchronous because the opening waits for the main queue; yielding lets it run.
    @Test func aPickerAskedToOpenItselfDoesSoOnceItHasAWindowAndOnceOnly() async throws {
        let button = Self.button()
        var opened = 0
        button.open = { _ in opened += 1 }

        button.openOnce()
        await waitForTheNextTurns()
        #expect(opened == 0, "opened with no window to open in")

        let window = NSWindow.parking(button)
        await waitForTheNextTurns()
        #expect(opened == 1, "the ask made before the window was lost")

        button.openOnce()
        button.openOnce()
        await waitForTheNextTurns()
        #expect(opened == 1)
        withExtendedLifetime(window) {}
    }

    /// The ask comes during the render that makes the control, before any window. A render after
    /// the person has Tabbed on must not pull the keyboard back.
    @Test func aPickerAskedToTakeTheFocusDoesSoOnceItHasAWindowAndOnceOnly() async throws {
        let button = Self.button()
        button.pickedWith = .keyboard
        await waitForTheNextTurns()

        let window = NSWindow.parking(button)
        await waitForTheNextTurns()
        #expect(window.firstResponder === button, "the ask made before the window was lost")

        window.makeFirstResponder(nil)
        button.pickedWith = .keyboard
        await waitForTheNextTurns()
        #expect(window.firstResponder !== button, "a later ask pulled the keyboard back")
    }

    /// The Shortcuts list is picked before its names are read and asked to open only once they are;
    /// a control that counted the focus as its one appearance never showed them.
    @Test func aPickerAskedToOpenAfterTakingTheFocusStillOpens() async throws {
        let button = Self.button()
        var opened = 0
        button.open = { _ in opened += 1 }
        let window = NSWindow.parking(button)

        button.pickedWith = .keyboard
        await waitForTheNextTurns()
        #expect(window.firstResponder === button)
        #expect(opened == 0)

        button.openOnce()
        await waitForTheNextTurns()
        #expect(opened == 1)
    }

    /// Read off the window as the list opens: the keyboard opens a control it has the focus on, and
    /// a click never gives a pop-up the focus.
    @Test func aPickSaysWhetherTheKeyboardOrThePointerMadeIt() throws {
        let button = Self.button()
        var picks: [ActionPicker.Pick] = []
        button.onPick = { picks.append($0) }
        let window = NSWindow.parking(button)
        let list = Self.list(of: button)
        let mute = try #require(Self.item("mute", in: list))

        button.entries.menuWillOpen(list)
        button.entries.picked(mute)
        try #require(window.makeFirstResponder(button))
        button.entries.menuWillOpen(list)
        button.entries.picked(mute)

        #expect(picks.map(\.id) == ["mute", "mute"])
        #expect(picks.map(\.input) == [.pointer, .keyboard])
    }

    @Test func aPickIsShownBeforeItIsHandedOn() throws {
        let button = Self.button()
        var shownWhenPicked: String?
        button.onPick = { _ in shownWhenPicked = Self.title(of: button).string }
        let mute = try #require(Self.item("mute", in: Self.list(of: button)))

        button.entries.picked(mute)

        #expect(shownWhenPicked == "Mute")
        #expect(button.shownID == "mute")
    }

    /// AppKit sizes a pop-up to its widest entry. The width is measured once per title, so a
    /// changed title has to be measured again.
    @Test func theWidthFollowsTheLabel() {
        let button = Self.button()
        button.show("mute")
        let short = button.intrinsicContentSize.width
        button.show("paste-text")
        #expect(button.intrinsicContentSize.width > short, "the width stayed at the shorter label's")
        button.show("mute")
        #expect(button.intrinsicContentSize.width == short)
    }

    @Test func newGroupsReplaceTheEntriesAndTheTitle() {
        let button = Self.button()
        button.groups = [ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "copy", name: "Duplicate", keycap: nil),
        ])]

        #expect(button.menu === Self.list(of: button))
        #expect(Self.list(of: button).items.compactMap { $0.representedObject as? String } == ["copy"])
        #expect(Self.title(of: button).string == "Duplicate")
    }

    /// The list lands its entry over the title and draws every name at the same height; a title
    /// whose keycap moved its name would show it jumping as the list opened.
    @Test func aKeycapLeavesTheNameWhereItIsWithoutOne() throws {
        let plain = try Self.nameRows(showing: ActionPicker.Entry(id: "a", name: "Return", keycap: nil))
        let keyed = try Self.nameRows(showing: ActionPicker.Entry(id: "a", name: "Return", keycap: "↩"))

        #expect(keyed == plain)
    }

    @Test func itIsAsWideAsItsTitleAndTheInsets() {
        let button = Self.button()
        let insets = EntryPopUp.TitleCell.titleInsets
        #expect(button.intrinsicContentSize.width
                == insets.left + insets.right + ceil(Self.title(of: button).size().width))
    }

    /// So the list AppKit opens over the control lines its chosen entry up with it.
    @Test func theTitleStartsWhereAStockPopUpsDoes() throws {
        let stock = NSPopUpButton(frame: .zero, pullsDown: false)
        stock.addItem(withTitle: "Copy")
        let ours = Self.button([ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "copy", name: "Copy", keycap: nil)])])
        #expect(try Self.inkStart(of: ours) == (try Self.inkStart(of: stock)))
    }

    // MARK: -

    /// Under light, whatever the machine is set to: the list is built for the appearance it pops
    /// under, and that must be the one `list(of:)` reads.
    private static func button(_ groups: [ActionPicker.Group] = PickerFixture.groups) -> EntryPopUp {
        let button = EntryPopUp()
        button.appearance = PickerFixture.aqua
        button.groups = groups
        button.show("copy")
        return button
    }

    private static func nameRows(showing entry: ActionPicker.Entry) throws -> ClosedRange<Int> {
        let button = button([ActionPicker.Group(header: nil, entries: [entry])])
        button.show(entry.id)
        let window = NSWindow.parking(button)
        window.appearance = PickerFixture.aqua
        button.frame = NSRect(origin: .zero, size: button.intrinsicContentSize)
        let name = (entry.name as NSString).size(withAttributes: [.font: NSFont.menuFont(ofSize: 0)])
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        let columns = 0..<Int((button.frame.minX + name.width + 16) * scale)
        let rows = (0..<bitmap.pixelsHigh).filter { y in
            columns.contains { x in
                // Ink over white: the view draws no background; the bezel is too faint to count.
                guard let pixel = bitmap.colorAt(x: x, y: y) else { return false }
                return pixel.alphaComponent * (1 - pixel.brightnessComponent) > 0.6
            }
        }
        return try #require(rows.first) ... (try #require(rows.last))
    }

    private static func inkInTitle(of button: EntryPopUp) throws -> Int {
        let window = NSWindow.parking(button)
        window.appearance = PickerFixture.aqua
        button.frame = NSRect(origin: .zero, size: button.intrinsicContentSize)
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        let title = Int(8 * scale)..<Int((button.frame.maxX - EntryPopUp.TitleCell.chrome + 8) * scale)
        let rows = Int(view.bounds.height - button.frame.maxY) * Int(scale)..<Int(view.bounds.height * scale)
        return title.reduce(0) { count, x in
            count + rows.filter { y in
                guard let pixel = bitmap.colorAt(x: x, y: y) else { return false }
                return pixel.alphaComponent * (1 - pixel.brightnessComponent) > 0.6
            }.count
        }
    }

    private static func inkReach(of button: EntryPopUp) throws -> CGFloat {
        let window = NSWindow.parking(button)
        window.appearance = PickerFixture.aqua
        button.frame = NSRect(origin: .zero, size: button.intrinsicContentSize)
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        let columns = 0..<Int((button.frame.maxX - EntryPopUp.TitleCell.titleInsets.right) * scale)
        let rows = Int(view.bounds.height - button.frame.maxY) * Int(scale)..<Int(view.bounds.height * scale)
        let inked = columns.filter { x in
            rows.contains { y in
                guard let pixel = bitmap.colorAt(x: x, y: y) else { return false }
                return pixel.alphaComponent * (1 - pixel.brightnessComponent) > 0.3
            }
        }
        return CGFloat(try #require(inked.last)) / scale
    }

    private static func inkStart(of button: NSPopUpButton) throws -> CGFloat {
        let window = NSWindow.parking(button)
        window.appearance = PickerFixture.aqua
        button.frame = NSRect(origin: .zero, size: button.intrinsicContentSize)
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
        let rows = Int(view.bounds.height - button.frame.maxY) * Int(scale)..<Int(view.bounds.height * scale)
        let first = (0..<bitmap.pixelsWide).first { x in
            rows.contains { y in
                guard let pixel = bitmap.colorAt(x: x, y: y) else { return false }
                return pixel.alphaComponent * (1 - pixel.brightnessComponent) > 0.6
            }
        }
        return CGFloat(try #require(first)) / scale
    }

    private static func list(of button: EntryPopUp) -> NSMenu {
        button.entries.menu(under: PickerFixture.aqua)
    }

    private static func width(of text: NSAttributedString, at index: Int) -> CGFloat? {
        (text.attribute(.attachment, at: index, effectiveRange: nil) as? NSTextAttachment)?.bounds.width
    }

    private static func title(of button: EntryPopUp) -> NSAttributedString {
        (button.cell as? EntryPopUp.TitleCell)?.shownTitle ?? NSAttributedString()
    }

    private static func chosen(in button: EntryPopUp) -> String? {
        button.selectedItem?.representedObject as? String
    }

    private static func item(_ id: String, in menu: NSMenu) -> NSMenuItem? {
        menu.items.first { ($0.representedObject as? String) == id }
    }

}
