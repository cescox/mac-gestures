import AppKit
import Testing

/// The pop-up that draws the label and pops the entries by hand, as the rules it must not break.
/// The keyboard and VoiceOver rules are invisible to anyone using a mouse.
@MainActor @Suite struct LabelOnlyPopUpTests {
    private nonisolated static let groups = [
        ActionPicker.Group(header: "Editing", entries: [
            ActionPicker.Entry(id: "copy", name: "Copy", combination: "⌘C"),
            ActionPicker.Entry(id: "paste-text", name: "Paste as Text", combination: "⌥⇧⌘V"),
        ]),
        ActionPicker.Group(header: "Media", entries: [
            ActionPicker.Entry(id: "mute", name: "Mute", combination: nil),
        ]),
    ]
    private static let aqua = NSAppearance(named: .aqua)!

    /// Space, Return and VoiceOver's press arrive at `performClick`, not `mouseDown`, and a pop-up
    /// answers them with its own one-item menu.
    @Test func keyboardActivationPresentsTheEntriesOnTheShownEntry() {
        let button = LabelOnlyPopUp()
        let entries = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        button.entries = entries
        button.entryFor = { id in Self.groups.flatMap(\.entries).first { $0.id == id } }
        button.show("paste-text")

        var presented: (menu: NSMenu, anchor: NSMenuItem?)?
        button.present = { menu, anchor, _, _ in presented = (menu, anchor) }
        button.performClick(nil)

        #expect(presented?.menu === entries)
        #expect((presented?.anchor?.representedObject as? String) == "paste-text")
    }

    /// The arrow keys do not go through `performClick`: AppKit opens the button's own menu, whose
    /// one item is the label, so each has to be sent to the entries by hand.
    @Test func theArrowKeysPresentTheEntriesRatherThanTheLabel() {
        let button = LabelOnlyPopUp()
        let entries = ActionPicker.entriesMenu(for: Self.groups, under: Self.aqua)
        button.entries = entries
        button.entryFor = { id in Self.groups.flatMap(\.entries).first { $0.id == id } }
        button.show("copy")

        var presented: NSMenu?
        button.present = { menu, _, _, _ in presented = menu }

        for arrow in [Self.downArrow, Self.upArrow] {
            presented = nil
            button.keyDown(with: arrow)
            #expect(presented === entries)
        }
    }

    /// VoiceOver performs `AXPress` and `AXShowMenu`, which AppKit answers from the cell without
    /// `performClick`: each route has to be sent to the entries itself.
    @Test func everyAccessibilityActionPresentsTheEntries() {
        let actions: [(String, (LabelOnlyPopUp) -> () -> Bool)] = [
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

    /// AppKit drops a click on a disabled control before `mouseDown`, which this control skips on
    /// its way to `performClick`, so a dimmed row would still pop its list. Every route ends in
    /// `performClick`.
    @Test func aDisabledControlPresentsNothingByAnyRoute() {
        let button = Self.button()
        button.isEnabled = false
        var presented: NSMenu?
        button.present = { menu, _, _, _ in presented = menu }

        button.performClick(nil)
        _ = button.accessibilityPerformPress()
        _ = button.accessibilityPerformShowMenu()
        button.keyDown(with: Self.downArrow)

        #expect(presented == nil)
    }

    /// The item holds a drawn string, so its title would be spoken with the keycap's attachment
    /// character. The words belong on the value alone: set on the button too, the name is said
    /// twice.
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

        let ticked = button.entries?.items.filter { $0.state == .on }
        #expect(ticked?.compactMap { $0.representedObject as? String } == ["mute"])
    }

    /// A keycap is a bitmap that keeps the colours it was drawn with while macOS turns a
    /// highlighted row's text white, so both the row left and the row entered are drawn again.
    @Test func theKeycapFollowsTheRowThePointerIsOn() {
        let button = Self.button()
        let entries = try! #require(button.entries)
        let copy = try! #require(entries.items.first { ($0.representedObject as? String) == "copy" })
        let paste = try! #require(entries.items.first { ($0.representedObject as? String) == "paste-text" })

        button.menu(entries, willHighlight: copy)
        #expect(button.highlightedID == "copy")

        button.menu(entries, willHighlight: paste)
        #expect(button.highlightedID == "paste-text")

        button.menu(entries, willHighlight: nil)
        #expect(button.highlightedID == nil)
    }

    @Test func anUnknownSelectionDrawsNothing() {
        let button = Self.button()
        button.show("no-such-entry")

        #expect(button.shownID == "no-such-entry")
        #expect(button.menu?.items.first?.attributedTitle?.length == 0)
        #expect(button.menu?.items.first?.accessibilityLabel() == nil)
        #expect(button.entries?.items.allSatisfy { $0.state == .off } == true)
    }

    /// A detail control appears with nothing chosen in it yet, so no selection draws and speaks the
    /// prompt.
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
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 0, "opened with no window to open in")

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 1, "the ask made before the window was lost")

        button.openOnce()
        button.openOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 1)
    }

    /// The ask comes during the render that makes the control, before any window. A render after
    /// the person has Tabbed on must not pull the keyboard back.
    @Test func aPickerAskedToTakeTheFocusDoesSoOnceItHasAWindowAndOnceOnly() async throws {
        let button = Self.button()
        button.focusOnce()
        try await Task.sleep(for: .milliseconds(50))

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.firstResponder === button, "the ask made before the window was lost")

        window.makeFirstResponder(nil)
        button.focusOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.firstResponder !== button, "a later ask pulled the keyboard back")
    }

    /// The Shortcuts list is picked before its names are read and asked to open only once they are;
    /// a control that counted the focus as its one appearance never showed them.
    @Test func aPickerAskedToOpenAfterTakingTheFocusStillOpens() async throws {
        let button = Self.button()
        var opened = 0
        button.present = { _, _, _, _ in opened += 1 }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)

        button.focusOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.firstResponder === button)
        #expect(opened == 0)

        button.openOnce()
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 1)
    }

    /// Asked from outside, it opens every time, hidden or not: the + on an empty row asks on each
    /// click. Nothing pops a menu into a view no window holds yet.
    @Test func aPickerAskedToOpenFromOutsideDoesSoEveryTime() async throws {
        let button = Self.button()
        var opened = 0
        button.present = { _, _, _, _ in opened += 1 }

        button.open(pressedWith: .pointer)
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 0, "opened with no window to open in")

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)
        button.isHidden = true

        button.open(pressedWith: .pointer)
        try await Task.sleep(for: .milliseconds(50))
        button.open(pressedWith: .pointer)
        try await Task.sleep(for: .milliseconds(50))
        #expect(opened == 2)
    }

    /// AppKit greys the title it draws but not the keycap, an image inside it, so the keycap has to
    /// dim with the name.
    @Test func aDisabledControlDimsItsKeycapWithItsName() throws {
        let button = Self.button()
        let full = try #require(button.menu?.items.first?.attributedTitle).keycapPixels()

        button.isEnabled = false

        #expect(try #require(button.menu?.items.first?.attributedTitle).keycapPixels() != full)
    }

    /// The menu is built in more than one place, so every entry is wired where it is set. That also
    /// keeps the button out of the closures it stores.
    @Test func everyEntryIsWiredWhenTheMenuIsHandedOver() {
        let button = Self.button()
        let entries = try! #require(button.entries)
        let choosable = entries.items.filter { $0.representedObject is String }

        #expect(choosable.count == 3)
        #expect(choosable.allSatisfy { $0.target as? LabelOnlyPopUp === button })
        #expect(choosable.allSatisfy { $0.action == #selector(LabelOnlyPopUp.picked(_:)) })
    }

    /// With nothing in force, a list opened from the keyboard lands on its first entry, or the
    /// keyboard has nothing to move from.
    @Test func aListOpenedFromTheKeyboardLandsOnItsFirstEntry() async throws {
        let button = Self.button()
        button.prompt = "Choose…"
        button.show("")
        var anchors: [String?] = []
        button.present = { _, anchor, _, _ in anchors.append(anchor?.representedObject as? String) }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)

        button.performClick(nil)
        try #require(window.makeFirstResponder(button))
        button.performClick(nil)
        window.makeFirstResponder(nil)
        button.open(pressedWith: .keyboard)
        try await Task.sleep(for: .milliseconds(50))
        button.open(pressedWith: .pointer)
        try await Task.sleep(for: .milliseconds(50))

        #expect(anchors == [nil, "copy", "copy", nil])
    }

    /// The keyboard picks from a control it has focus on and the pointer never focuses a pop-up, so
    /// which made the pick is read off the window when the entry fires.
    @Test func aPickSaysWhetherTheKeyboardOrThePointerMadeIt() throws {
        let button = Self.button()
        var picks: [ActionPicker.Pick] = []
        button.onPick = { picks.append($0) }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                              styleMask: [], backing: .buffered, defer: false)
        window.contentView?.addSubview(button)
        let mute = try #require(button.entries?.items.first { ($0.representedObject as? String) == "mute" })

        button.picked(mute)
        try #require(window.makeFirstResponder(button))
        button.picked(mute)

        #expect(picks.map(\.id) == ["mute", "mute"])
        #expect(picks.map(\.input) == [.pointer, .keyboard])
    }

    /// Before macOS 26.4 the delegate is not told the highlight has gone for the topmost open menu,
    /// and this menu always is: the last row the pointer was on keeps the keycap drawn for a blue
    /// background.
    @Test func closingTheMenuLeavesNoRowDrawnLit() throws {
        let button = Self.button()
        let entries = try #require(button.entries)
        let copy = try #require(entries.items.first { ($0.representedObject as? String) == "copy" })
        let plain = try #require(copy.attributedTitle).keycapPixels()

        button.menu(entries, willHighlight: copy)
        button.menuDidClose(entries)

        #expect(button.highlightedID == nil)
        #expect(try #require(copy.attributedTitle).keycapPixels() == plain)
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
        #expect(origin == LabelOnlyPopUp.menuOrigin)

        button.show("")
        button.performClick(nil)
        let listWidth = try #require(button.entries?.size.width)
        #expect(origin == NSPoint(x: 80 + 30 - listWidth, y: LabelOnlyPopUp.menuOrigin.y))
    }

    /// AppKit keeps a pop-up's own menu at least as wide as its button; this one is popped by hand,
    /// so it has to say so.
    @Test func theEntriesAreNeverNarrowerThanTheButton() {
        let button = Self.button()
        button.setFrameSize(NSSize(width: 220, height: 24))
        button.present = { _, _, _, _ in }

        button.performClick(nil)

        #expect(button.entries?.minimumWidth == 220)
    }

    /// A keycap is a bitmap, so the entries are rebuilt when the appearance changes, and a fresh
    /// menu has nothing ticked.
    @Test func theTickSurvivesTheRebuildAnAppearanceChangeCauses() {
        let button = Self.button()
        button.buildEntries = { ActionPicker.entriesMenu(for: Self.groups, under: $0) }
        button.show("mute")

        button.viewDidChangeEffectiveAppearance()

        let ticked = button.entries?.items.filter { $0.state == .on }
        #expect(ticked?.compactMap { $0.representedObject as? String } == ["mute"])
    }

    /// The control, with its entries and a label, under the appearance the entries were built for:
    /// a redrawn keycap is coloured for the control's, and must match the entries'.
    private static func button() -> LabelOnlyPopUp {
        let button = LabelOnlyPopUp()
        button.appearance = aqua
        button.entries = ActionPicker.entriesMenu(for: groups, under: aqua)
        button.entryFor = { id in groups.flatMap(\.entries).first { $0.id == id } }
        button.show("copy")
        return button
    }

    private static let downArrow = NSEvent.keyPress(125, typing: String(UnicodeScalar(NSDownArrowFunctionKey)!))
    private static let upArrow = NSEvent.keyPress(126, typing: String(UnicodeScalar(NSUpArrowFunctionKey)!))
}
