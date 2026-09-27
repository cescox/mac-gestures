import AppKit
import Testing

/// The pop-up that draws the label and pops the entries by hand: what it draws, and every way it
/// opens. The list it pops is `EntriesMenuTests`'. The keyboard and VoiceOver rules are invisible
/// to a mouse user.
@MainActor @Suite struct EntryPopUpTests {
    /// Space, Return and VoiceOver's press arrive at `performClick`, not `mouseDown`, and would
    /// open a menu holding only the label, so activation has to present the entries itself.
    @Test func keyboardActivationPresentsTheEntriesOnTheShownEntry() {
        let button = Self.button()
        button.show("paste-text")

        var presented: (menu: NSMenu, anchor: NSMenuItem?)?
        button.entries.present = { menu, anchor, _, _ in presented = (menu, anchor) }
        button.performClick(nil)

        #expect(presented?.menu === Self.list(of: button))
        #expect((presented?.anchor?.representedObject as? String) == "paste-text")
    }

    /// The arrow keys do not go through `performClick`: AppKit opens the button's own menu, whose
    /// one item is the label, so each has to be sent to the entries by hand.
    @Test func theArrowKeysPresentTheEntriesRatherThanTheLabel() {
        let button = Self.button()
        var presented: NSMenu?
        button.entries.present = { menu, _, _, _ in presented = menu }

        for arrow in [Self.downArrow, Self.upArrow] {
            presented = nil
            button.keyDown(with: arrow)
            #expect(presented === Self.list(of: button))
        }
    }

    /// VoiceOver performs `AXPress` and `AXShowMenu`, which AppKit answers from the cell without
    /// `performClick`: each route has to be sent to the entries itself.
    @Test func everyAccessibilityActionPresentsTheEntries() {
        let actions: [(String, (EntryPopUp) -> () -> Bool)] = [
            ("AXPress", { button in button.accessibilityPerformPress }),
            ("AXShowMenu", { button in button.accessibilityPerformShowMenu }),
        ]
        for (name, action) in actions {
            let button = Self.button()
            var presented: NSMenu?
            button.entries.present = { menu, _, _, _ in presented = menu }

            #expect(action(button)() == true, "\(name) was not answered")
            #expect(presented === Self.list(of: button), "\(name) opened the wrong menu")
        }
    }

    /// A pop-up is read as description, then role, then value: labelling the button as well says
    /// the name twice. A stock pop-up answers `value "Copy, ⌘C"` and no description.
    @Test func theEntryOnShowIsSpokenAsWordsAndSaidOnce() {
        let button = Self.button()
        let item = button.menu?.items.first

        #expect(item?.title.contains("\u{fffc}") == true)
        #expect(item?.accessibilityLabel() == "Copy, ⌘C")
        #expect(button.accessibilityLabel() == nil)
    }

    /// This pop-up pops a menu it does not own, so it has to draw pressed by hand while the menu is
    /// up, as a stock pop-up does.
    @Test func theButtonDrawsPressedWhileTheEntriesAreUp() {
        let button = Self.button()
        var whileOpen: Bool?
        button.entries.present = { _, _, _, _ in whileOpen = button.isHighlighted }

        button.performClick(nil)

        #expect(whileOpen == true)
        #expect(button.isHighlighted == false)
    }

    @Test func anUnknownSelectionDrawsNothing() {
        let button = Self.button()
        button.show("no-such-entry")

        #expect(button.shownID == "no-such-entry")
        #expect(button.menu?.items.first?.attributedTitle?.length == 0)
        #expect(button.menu?.items.first?.accessibilityLabel() == nil)
        #expect(Self.list(of: button).items.allSatisfy { $0.state == .off })
    }

    /// A detail control appears with nothing chosen in it yet, and a blank control with a chevron
    /// would read as a fault, so no selection draws and speaks the prompt.
    @Test func aSelectionNoEntryCarriesDrawsThePrompt() {
        let button = Self.button()
        button.prompt = "Add Action"
        button.show("")

        #expect(button.menu?.items.first?.attributedTitle?.string == "Add Action")
        #expect(button.menu?.items.first?.accessibilityLabel() == "Add Action")
    }

    /// The width is measured once per title, so whatever changes the title must measure it again.
    @Test func aNewPromptIsDrawnAndMeasured() {
        let button = Self.button()
        button.prompt = "Add"
        button.show("")
        let short = button.intrinsicContentSize.width

        button.prompt = "Add an Action to This Gesture"

        #expect(button.menu?.items.first?.attributedTitle?.string == "Add an Action to This Gesture")
        #expect(button.intrinsicContentSize.width > short, "the width stayed at the old prompt's")
    }

    @Test func anEntryOnShowOutranksThePrompt() {
        let button = Self.button()
        button.prompt = "Add Action"
        button.show("mute")

        #expect(button.menu?.items.first?.attributedTitle?.string == "Mute")
    }

    /// It is asked again on every render, and a menu that reopened on each could never be
    /// dismissed. Asked before it is in a window it waits for one, as no later render is promised.
    /// Asynchronous because the opening waits for the main queue; yielding lets it run.
    @Test func aPickerAskedToOpenItselfDoesSoOnceItHasAWindowAndOnceOnly() async throws {
        let button = Self.button()
        var opened = 0
        button.entries.present = { _, _, _, _ in opened += 1 }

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
        button.focusOnce()
        await waitForTheNextTurns()

        let window = NSWindow.parking(button)
        await waitForTheNextTurns()
        #expect(window.firstResponder === button, "the ask made before the window was lost")

        window.makeFirstResponder(nil)
        button.focusOnce()
        await waitForTheNextTurns()
        #expect(window.firstResponder !== button, "a later ask pulled the keyboard back")
    }

    /// The Shortcuts list is picked before its names are read and asked to open only once they are;
    /// a control that counted the focus as its one appearance never showed them.
    @Test func aPickerAskedToOpenAfterTakingTheFocusStillOpens() async throws {
        let button = Self.button()
        var opened = 0
        button.entries.present = { _, _, _, _ in opened += 1 }
        let window = NSWindow.parking(button)

        button.focusOnce()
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
        button.entries.present = { _, _, _, _ in }
        let window = NSWindow.parking(button)
        let mute = try #require(Self.item("mute", in: Self.list(of: button)))

        button.performClick(nil)
        button.entries.picked(mute)
        try #require(window.makeFirstResponder(button))
        button.performClick(nil)
        button.entries.picked(mute)

        #expect(picks.map(\.id) == ["mute", "mute"])
        #expect(picks.map(\.input) == [.pointer, .keyboard])
    }

    @Test func aPickIsShownBeforeItIsHandedOn() throws {
        let button = Self.button()
        var shownWhenPicked: String?
        button.onPick = { _ in shownWhenPicked = button.menu?.items.first?.attributedTitle?.string }
        let mute = try #require(Self.item("mute", in: Self.list(of: button)))

        button.entries.picked(mute)

        #expect(shownWhenPicked == "Mute")
        #expect(button.shownID == "mute")
    }

    /// The control is as wide as what it shows: its width is measured once per title, not on every
    /// layout pass, so a changed title has to be measured again.
    @Test func theWidthFollowsTheLabel() {
        let button = Self.button()
        button.show("mute")
        let short = button.intrinsicContentSize.width
        button.show("paste-text")
        #expect(button.intrinsicContentSize.width > short, "the width stayed at the shorter label's")
        button.show("mute")
        #expect(button.intrinsicContentSize.width == short)
    }

    @Test func newGroupsReplaceTheEntriesAndTheLabel() {
        let button = Self.button()
        button.groups = [ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "copy", name: "Duplicate", keycap: nil),
        ])]

        #expect(Self.list(of: button).items.compactMap { $0.representedObject as? String } == ["copy"])
        #expect(button.menu?.items.first?.attributedTitle?.string == "Duplicate")
    }

    /// The list lands its entry over the title and draws every name at the same height; a title
    /// whose keycap moved its name would show it jumping as the list opened.
    @Test func aKeycapLeavesTheNameWhereItIsWithoutOne() throws {
        let plain = try Self.nameRows(showing: ActionPicker.Entry(id: "a", name: "Return", keycap: nil))
        let keyed = try Self.nameRows(showing: ActionPicker.Entry(id: "a", name: "Return", keycap: "↩"))

        #expect(keyed == plain)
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

    private static func list(of button: EntryPopUp) -> NSMenu {
        button.entries.menu(under: PickerFixture.aqua)
    }

    private static func item(_ id: String, in menu: NSMenu) -> NSMenuItem? {
        menu.items.first { ($0.representedObject as? String) == id }
    }


    private static let downArrow = NSEvent.keyPress(125, typing: String(UnicodeScalar(NSDownArrowFunctionKey)!))
    private static let upArrow = NSEvent.keyPress(126, typing: String(UnicodeScalar(NSUpArrowFunctionKey)!))
}
