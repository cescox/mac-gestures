import AppKit
import Testing

/// The pop-up that draws the label and pops the entries by hand. The keyboard and VoiceOver rules
/// are invisible to a mouse user: a control can look finished and open a menu of one item.
@MainActor @Suite struct EntryPopUpTests {
    /// Space, Return and VoiceOver's press arrive at `performClick`, not `mouseDown`, and would
    /// open a menu holding only the label, so activation has to present the entries itself.
    @Test func keyboardActivationPresentsTheEntriesOnTheShownEntry() {
        let button = Self.button()
        button.show("paste-text")

        var presented: (menu: NSMenu, anchor: NSMenuItem?)?
        button.present = { menu, anchor, _, _ in presented = (menu, anchor) }
        button.performClick(nil)

        #expect(presented?.menu === button.entries)
        #expect((presented?.anchor?.representedObject as? String) == "paste-text")
    }

    /// The arrow keys do not go through `performClick`: AppKit opens the button's own menu, whose
    /// one item is the label, so each has to be sent to the entries by hand.
    @Test func theArrowKeysPresentTheEntriesRatherThanTheLabel() {
        let button = Self.button()
        var presented: NSMenu?
        button.present = { menu, _, _, _ in presented = menu }

        for arrow in [Self.downArrow, Self.upArrow] {
            presented = nil
            button.keyDown(with: arrow)
            #expect(presented === button.entries)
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
            button.present = { menu, _, _, _ in presented = menu }

            #expect(action(button)() == true, "\(name) was not answered")
            #expect(presented === button.entries, "\(name) opened the wrong menu")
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
        button.present = { _, _, _, _ in whileOpen = button.isHighlighted }

        button.performClick(nil)

        #expect(whileOpen == true)
        #expect(button.isHighlighted == false)
    }

    /// A menu built fresh for a different selection must not keep the old tick.
    @Test func onlyTheEntryOnShowIsTicked() {
        let button = Self.button()
        button.show("mute")

        let ticked = button.entries.items.filter { $0.state == .on }
        #expect(ticked.compactMap { $0.representedObject as? String } == ["mute"])
    }

    /// A keycap is a bitmap and cannot follow the row it sits on: macOS turns a highlighted row's
    /// text white but not its glyphs, so both the row left and the row entered are drawn again.
    @Test func theKeycapFollowsTheRowThePointerIsOn() throws {
        let button = Self.button()
        let entries = button.entries
        let copy = try #require(Self.item("copy", in: entries))
        let paste = try #require(Self.item("paste-text", in: entries))
        let plain = (copy: Self.keycap(of: copy), paste: Self.keycap(of: paste))

        button.menu(entries, willHighlight: copy)
        #expect(Self.keycap(of: copy) != plain.copy)

        button.menu(entries, willHighlight: paste)
        #expect(Self.keycap(of: copy) == plain.copy)
        #expect(Self.keycap(of: paste) != plain.paste)

        button.menu(entries, willHighlight: nil)
        #expect(Self.keycap(of: paste) == plain.paste)
    }

    @Test func anUnknownSelectionDrawsNothing() {
        let button = Self.button()
        button.show("no-such-entry")

        #expect(button.shownID == "no-such-entry")
        #expect(button.menu?.items.first?.attributedTitle?.length == 0)
        #expect(button.menu?.items.first?.accessibilityLabel() == nil)
        #expect(button.entries.items.allSatisfy { $0.state == .off })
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
        button.present = { _, _, _, _ in opened += 1 }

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
        button.present = { _, _, _, _ in opened += 1 }
        let window = NSWindow.parking(button)

        button.focusOnce()
        await waitForTheNextTurns()
        #expect(window.firstResponder === button)
        #expect(opened == 0)

        button.openOnce()
        await waitForTheNextTurns()
        #expect(opened == 1)
    }

    /// Every new request opens the list, hidden or not; one already answered opens nothing. Waits
    /// as `openOnce` does: nothing pops a menu into a view no window holds yet.
    @Test func aPickerAskedToOpenFromOutsideDoesSoForEveryNewRequest() async throws {
        let button = Self.button()
        var opened = 0
        button.present = { _, _, _, _ in opened += 1 }

        Self.ask(button, with: .pointer)
        await waitForTheNextTurns()
        #expect(opened == 0, "opened with no window to open in")

        let window = NSWindow.parking(button)
        button.isHidden = true

        Self.ask(button, with: .pointer)
        await waitForTheNextTurns()
        let answered = button.openRequest
        button.openRequest = answered
        Self.ask(button, with: .pointer)
        await waitForTheNextTurns()
        #expect(opened == 2)
        withExtendedLifetime(window) {}
    }

    @Test func everyEntryIsWiredToThePick() {
        let button = Self.button()
        button.viewDidChangeEffectiveAppearance()
        let choosable = button.entries.items.filter { $0.representedObject is String }

        #expect(choosable.count == 3)
        #expect(choosable.allSatisfy { $0.target as? EntryPopUp === button })
        #expect(choosable.allSatisfy { $0.action == #selector(EntryPopUp.picked(_:)) })
    }

    /// With nothing in force, a list opened from the keyboard lands on its first entry, or the
    /// keyboard has nothing to move from.
    @Test func aListOpenedFromTheKeyboardLandsOnItsFirstEntry() async throws {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("")
        var anchors: [String?] = []
        button.present = { _, anchor, _, _ in anchors.append(anchor?.representedObject as? String) }
        let window = NSWindow.parking(button)

        button.performClick(nil)
        try #require(window.makeFirstResponder(button))
        button.performClick(nil)
        window.makeFirstResponder(nil)
        Self.ask(button, with: .keyboard)
        await waitForTheNextTurns()
        Self.ask(button, with: .pointer)
        await waitForTheNextTurns()

        #expect(anchors == [nil, "copy", "copy", nil])
    }

    /// Read off the window as the list opens: the keyboard opens a control it has the focus on, and
    /// a click never gives a pop-up the focus.
    @Test func aPickSaysWhetherTheKeyboardOrThePointerMadeIt() throws {
        let button = Self.button()
        var picks: [ActionPicker.Pick] = []
        button.onPick = { picks.append($0) }
        button.present = { _, _, _, _ in }
        let window = NSWindow.parking(button)
        let mute = try #require(Self.item("mute", in: button.entries))

        button.performClick(nil)
        button.picked(mute)
        try #require(window.makeFirstResponder(button))
        button.performClick(nil)
        button.picked(mute)

        #expect(picks.map(\.id) == ["mute", "mute"])
        #expect(picks.map(\.input) == [.pointer, .keyboard])
    }

    /// A hidden picker never has the focus, so the window cannot say what made the pick; the
    /// control keeps what asked for the list until the pick.
    @Test func aPickFromAListTheKeyboardAskedOpenSaysKeyboardHiddenOrNot() async throws {
        let button = Self.button()
        var picks: [ActionPicker.Pick] = []
        button.onPick = { picks.append($0) }
        button.present = { _, _, _, _ in }
        let window = NSWindow.parking(button)
        button.isHidden = true
        let mute = try #require(Self.item("mute", in: button.entries))

        Self.ask(button, with: .keyboard)
        await waitForTheNextTurns()
        button.picked(mute)
        Self.ask(button, with: .pointer)
        await waitForTheNextTurns()
        button.picked(mute)

        #expect(picks.map(\.input) == [.keyboard, .pointer])
        withExtendedLifetime(window) {}
    }

    /// Before macOS 26.4 the delegate is not told the highlight has gone for the topmost open menu,
    /// and this menu always is: the last row the pointer was on keeps the keycap drawn for a blue
    /// background.
    @Test func closingTheMenuLeavesNoRowDrawnLit() throws {
        let button = Self.button()
        let entries = button.entries
        let copy = try #require(Self.item("copy", in: entries))
        let plain = Self.keycap(of: copy)

        button.menu(entries, willHighlight: copy)
        button.menuDidClose(entries)

        #expect(Self.keycap(of: copy) == plain)
    }

    /// With no entry in force the list is placed by its trailing edge, which has to be the +'s: the
    /// + opened it from a hidden control.
    @Test func aListWithNoEntryInForceEndsWhereThePlusEnds() throws {
        let button = Self.button()
        button.setFrameSize(NSSize(width: 80, height: 24))
        button.listOverhang = 30
        var origin: NSPoint?
        button.present = { _, _, at, _ in origin = at }

        button.performClick(nil)
        #expect(origin == EntryPopUp.menuOrigin)

        button.show("")
        button.performClick(nil)
        let listWidth = button.entries.size.width
        #expect(origin == NSPoint(x: 80 + 30 - listWidth, y: EntryPopUp.menuOrigin.y))
    }

    /// AppKit keeps a pop-up's own menu at least as wide as its button; this one is popped by hand,
    /// so it has to say so.
    @Test func theEntriesAreNeverNarrowerThanTheButton() {
        let button = Self.button()
        button.setFrameSize(NSSize(width: 220, height: 24))
        button.present = { _, _, _, _ in }

        button.performClick(nil)

        #expect(button.entries.minimumWidth == 220)
    }

    /// A keycap is a bitmap, so the entries are rebuilt when the appearance changes, and a fresh
    /// menu has nothing ticked.
    @Test func theTickSurvivesTheRebuildAnAppearanceChangeCauses() {
        let button = Self.button()
        let before = button.entries
        button.show("mute")

        button.viewDidChangeEffectiveAppearance()

        #expect(button.entries !== before, "nothing was rebuilt")
        let ticked = button.entries.items.filter { $0.state == .on }
        #expect(ticked.compactMap { $0.representedObject as? String } == ["mute"])
    }

    @Test func newGroupsReplaceTheEntriesAndTheLabel() {
        let button = Self.button()
        button.groups = [ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "copy", name: "Duplicate", keycap: nil),
        ])]

        #expect(button.entries.items.compactMap { $0.representedObject as? String } == ["copy"])
        #expect(button.menu?.items.first?.attributedTitle?.string == "Duplicate")
    }

    // MARK: - The list it pops

    /// Once an item carries an `attributedTitle`, AppKit synthesises `title` from the drawn string,
    /// so reading it to learn what was picked silently finds nothing.
    @Test func everyEntryCarriesItsIdentityWhereItCanBeRead() {
        let ids = Self.button().entries.items.compactMap { $0.representedObject as? String }
        #expect(ids == ["copy", "paste-text", "mute"])
    }

    @Test func titleIsNotTheNameOnceAnEntryIsDrawn() {
        #expect(Self.item("copy", in: Self.button().entries)?.title != "Copy")
    }

    /// Setting a key equivalent to show ⌘C also binds it, firing the entry whenever ⌘C is pressed
    /// in the window.
    @Test func noEntryBindsTheCombinationItDisplays() {
        #expect(Self.button().entries.items.allSatisfy { $0.keyEquivalent.isEmpty })
    }

    @Test func headingsAreSectionHeaders() {
        let headings = Self.button().entries.items.filter(\.isSectionHeader)

        #expect(headings.map(\.title) == ["Editing", "Media"])
        #expect(headings.allSatisfy { $0.representedObject == nil })
    }

    @Test func aLineSeparatesEachGroupFromTheOneBefore() {
        let menu = Self.button().entries

        #expect(menu.items.filter(\.isSeparatorItem).count == PickerFixture.groups.count - 1)
        #expect(menu.items.first?.isSectionHeader == true)
    }

    @Test func aGroupWithNoHeadingDrawsItsLineAndNoHeading() {
        let menu = Self.button(PickerFixture.groups + [
            ActionPicker.Group(header: nil, entries: [
                ActionPicker.Entry(id: "nothing", name: "Nothing", keycap: nil),
            ]),
        ]).entries

        #expect(menu.items.filter(\.isSectionHeader).map(\.title) == ["Editing", "Media"])
        #expect(menu.items.filter(\.isSeparatorItem).count == 2)
        #expect(menu.items.last?.representedObject as? String == "nothing")
    }

    /// A menu item is announced from its accessibility title and the button's value from its label.
    /// With only the label set, VoiceOver read the drawn title, keycap attachment and all.
    @Test func everyEntryIsAnnouncedWithItsCombination() {
        let copy = Self.item("copy", in: Self.button().entries)

        #expect(copy?.accessibilityTitle() == "Copy, ⌘C")
        #expect(copy?.accessibilityLabel() == "Copy, ⌘C")
    }

    @Test func anEmptyListDrawsNoEntries() {
        #expect(Self.button([]).entries.items.isEmpty)
        #expect(EntryPopUp.columnStop(for: []) == EntryPopUp.gap)
    }

    /// AppKit greys the item and refuses the pick; the id stays so the entry in force can still be
    /// ticked.
    @Test func aDisabledEntryIsGreyedAndKeepsItsIdentity() throws {
        var shortcut = ActionPicker.Entry(id: "runShortcut", name: "Run Shortcut…", keycap: nil)
        shortcut.isEnabled = false
        let menu = Self.button([ActionPicker.Group(header: nil, entries: [shortcut])]).entries
        let item = try #require(menu.items.first)

        #expect(item.isEnabled == false)
        #expect(item.representedObject as? String == "runShortcut")
        #expect(menu.items.count == 1)
    }

    // MARK: -

    /// Under light, whatever the machine is set to: a keycap the control redraws is coloured for
    /// the control's appearance, and must match the entries'.
    private static func button(_ groups: [ActionPicker.Group] = PickerFixture.groups) -> EntryPopUp {
        let button = EntryPopUp()
        button.appearance = PickerFixture.aqua
        button.groups = groups
        button.show("copy")
        return button
    }

    private static func ask(_ button: EntryPopUp, with input: Input) {
        button.openRequest = ActionPicker.OpenRequest(input: input, count: (button.openRequest?.count ?? 0) + 1)
    }

    private static func item(_ id: String, in menu: NSMenu) -> NSMenuItem? {
        menu.items.first { ($0.representedObject as? String) == id }
    }

    private static func keycap(of item: NSMenuItem) -> Data? {
        item.attributedTitle?.keycapPixels()
    }

    private static let downArrow = NSEvent.keyPress(125, typing: String(UnicodeScalar(NSDownArrowFunctionKey)!))
    private static let upArrow = NSEvent.keyPress(126, typing: String(UnicodeScalar(NSUpArrowFunctionKey)!))
}
