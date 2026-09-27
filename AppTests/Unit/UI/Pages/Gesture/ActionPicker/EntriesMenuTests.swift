import AppKit
import Testing

/// The list a picker opens: what is in it, and what a pick of one hands back. Several rules here
/// are invisible on screen.
@MainActor @Suite struct EntriesMenuTests {
    // MARK: - What is in it

    /// Once an item carries an `attributedTitle`, AppKit synthesises `title` from it, as the drawn
    /// string ("Copy\t\u{fffc}"). Reading `title` to learn what was picked looks up nothing.
    @Test func everyEntryCarriesItsIdentityWhereItCanBeRead() {
        let ids = Self.menu(of: Self.entries()).items.compactMap { $0.representedObject as? String }
        #expect(ids == ["copy", "paste-text", "mute"])
    }

    @Test func titleIsNotTheNameOnceAnEntryIsDrawn() {
        #expect(Self.item("copy", in: Self.menu(of: Self.entries()))?.title != "Copy")
    }

    /// Setting a key equivalent to show ⌘C also binds it, firing the entry whenever ⌘C is pressed
    /// in the window.
    @Test func noEntryBindsTheCombinationItDisplays() {
        #expect(Self.menu(of: Self.entries()).items.allSatisfy { $0.keyEquivalent.isEmpty })
    }

    @Test func headingsAreSectionHeaders() {
        let headings = Self.menu(of: Self.entries()).items.filter(\.isSectionHeader)

        #expect(headings.map(\.title) == ["Editing", "Media"])
        #expect(headings.allSatisfy { $0.representedObject == nil })
    }

    @Test func aLineSeparatesEachGroupFromTheOneBefore() {
        let menu = Self.menu(of: Self.entries())

        #expect(menu.items.filter(\.isSeparatorItem).count == PickerFixture.groups.count - 1)
        #expect(menu.items.first?.isSectionHeader == true)
    }

    @Test func aGroupWithNoHeadingDrawsItsLineAndNoHeading() {
        let menu = Self.menu(of: Self.entries(PickerFixture.groups + [
            ActionPicker.Group(header: nil, entries: [
                ActionPicker.Entry(id: "nothing", name: "Nothing", keycap: nil),
            ]),
        ]))

        #expect(menu.items.filter(\.isSectionHeader).map(\.title) == ["Editing", "Media"])
        #expect(menu.items.filter(\.isSeparatorItem).count == 2)
        #expect(menu.items.last?.representedObject as? String == "nothing")
    }

    /// Both are set because they are read in different places: with only the label, VoiceOver read
    /// the entries as `"Copy ￼"`, the keycap attachment included and the combination never spoken.
    @Test func everyEntryIsAnnouncedWithItsCombination() {
        let copy = Self.item("copy", in: Self.menu(of: Self.entries()))

        #expect(copy?.accessibilityTitle() == "Copy, ⌘C")
        #expect(copy?.accessibilityLabel() == "Copy, ⌘C")
    }

    @Test func anEmptyListDrawsNoEntries() {
        #expect(Self.menu(of: Self.entries([])).items.isEmpty)
        #expect(ActionPicker.Entry.columnStop(for: []) == ActionPicker.Entry.gap)
    }

    /// AppKit greys the item and refuses the pick; the id stays so the entry in force can still be
    /// ticked.
    @Test func aDisabledEntryIsGreyedAndKeepsItsIdentity() throws {
        var shortcut = ActionPicker.Entry(id: "runShortcut", name: "Run Shortcut…", keycap: nil)
        shortcut.isEnabled = false
        let menu = Self.menu(of: Self.entries([ActionPicker.Group(header: nil, entries: [shortcut])]))
        let item = try #require(menu.items.first)

        #expect(item.isEnabled == false)
        #expect(item.representedObject as? String == "runShortcut")
        #expect(menu.items.count == 1)
    }

    @Test func newGroupsReplaceTheEntries() {
        let entries = Self.entries()
        _ = Self.menu(of: entries)
        entries.groups = [ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "copy", name: "Duplicate", keycap: nil),
        ])]

        let items = Self.menu(of: entries).items
        #expect(items.compactMap { $0.representedObject as? String } == ["copy"])
        #expect(items.first?.title == "Duplicate")
    }

    // MARK: - The tick

    @Test func onlyTheSelectionIsTicked() {
        let entries = Self.entries()
        #expect(Self.ticked(in: Self.menu(of: entries)) == ["copy"])

        entries.selection = "mute"
        #expect(Self.ticked(in: Self.menu(of: entries)) == ["mute"])

        entries.selection = "no-such-entry"
        #expect(Self.ticked(in: Self.menu(of: entries)).isEmpty)
    }

    @Test func theTickSurvivesTheRebuildAnAppearanceCauses() {
        let entries = Self.entries()
        let light = Self.menu(of: entries)
        entries.selection = "mute"

        let dark = entries.menu(under: NSAppearance(named: .darkAqua)!)

        #expect(dark !== light, "nothing was rebuilt")
        #expect(Self.ticked(in: dark) == ["mute"])
        #expect(Self.menu(of: entries) !== dark, "the light menu was not rebuilt for light")
    }

    // MARK: - The keycap under the highlight

    /// macOS turns a highlighted row's text white but not a keycap bitmap, which in light mode
    /// leaves dark glyphs on the blue row. Both the row left and the row entered are drawn again.
    @Test func theKeycapFollowsTheRowThePointerIsOn() throws {
        let entries = Self.entries()
        let menu = Self.menu(of: entries)
        let copy = try #require(Self.item("copy", in: menu))
        let paste = try #require(Self.item("paste-text", in: menu))
        let plain = (copy: Self.keycap(of: copy), paste: Self.keycap(of: paste))

        entries.menu(menu, willHighlight: copy)
        #expect(Self.keycap(of: copy) != plain.copy)

        entries.menu(menu, willHighlight: paste)
        #expect(Self.keycap(of: copy) == plain.copy)
        #expect(Self.keycap(of: paste) != plain.paste)

        entries.menu(menu, willHighlight: nil)
        #expect(Self.keycap(of: paste) == plain.paste)
    }

    /// Before macOS 26.4 the delegate is not told the highlight has gone for the topmost open menu,
    /// and this menu always is: the last row the pointer was on keeps the keycap drawn for a blue
    /// background.
    @Test func closingTheMenuLeavesNoRowDrawnLit() throws {
        let entries = Self.entries()
        let menu = Self.menu(of: entries)
        let copy = try #require(Self.item("copy", in: menu))
        let plain = Self.keycap(of: copy)

        entries.menu(menu, willHighlight: copy)
        entries.menuDidClose(menu)

        #expect(Self.keycap(of: copy) == plain)
    }

    // MARK: - A pick

    @Test func everyEntryIsWiredToThePick() {
        let entries = Self.entries()
        let choosable = entries.menu(under: NSAppearance(named: .darkAqua)!).items
            .filter { $0.representedObject is String }

        #expect(choosable.count == 3)
        #expect(choosable.allSatisfy { $0.target as? EntriesMenu === entries })
        #expect(choosable.allSatisfy { $0.action == #selector(EntriesMenu.picked(_:)) })
    }

    /// A pick says what opened its list, because a control the keyboard picked is where the
    /// keyboard should be.
    @Test func aPickSaysWhatOpenedTheList() throws {
        let entries = Self.entries()
        var picks: [ActionPicker.Pick] = []
        entries.onPick = { picks.append($0) }
        entries.present = { _, _, _, _ in }
        let mute = try #require(Self.item("mute", in: Self.menu(of: entries)))

        entries.popUp(from: Self.opener(), openedWith: .keyboard)
        entries.picked(mute)
        entries.popUp(from: Self.opener(), openedWith: .pointer)
        entries.picked(mute)

        #expect(picks == [ActionPicker.Pick(id: "mute", input: .keyboard),
                          ActionPicker.Pick(id: "mute", input: .pointer)])
    }

    // MARK: - Where it lands

    @Test func theEntryInForceLandsOverTheOpener() {
        let entries = Self.entries()
        entries.selection = "paste-text"
        var presented: (anchor: String?, origin: NSPoint)?
        entries.present = { _, anchor, origin, _ in
            presented = (anchor?.representedObject as? String, origin)
        }

        entries.popUp(from: Self.opener(), openedWith: .pointer)

        #expect(presented?.anchor == "paste-text")
        #expect(presented?.origin == EntriesMenu.origin)
    }

    @Test func aListWithNoEntryInForceEndsWhereTheOpenerEnds() {
        let entries = Self.entries()
        entries.selection = ""
        var presented: (anchor: NSMenuItem?, origin: NSPoint)?
        entries.present = { _, anchor, origin, _ in presented = (anchor, origin) }

        entries.popUp(from: Self.opener(width: 80), openedWith: .pointer)

        let listWidth = Self.menu(of: entries).size.width
        #expect(presented?.anchor == nil)
        #expect(presented?.origin == NSPoint(x: 80 - listWidth, y: 0))
    }

    /// A list with nothing lit gives the keyboard nothing to move from.
    @Test func aListTheKeyboardOpenedLightsItsFirstEntryWhereThePointersLands() {
        let entries = Self.entries(Self.headedBelowTheTop)
        entries.selection = ""
        var presented: (anchor: String?, origin: NSPoint)?
        entries.present = { _, anchor, origin, _ in
            presented = (anchor?.representedObject as? String, origin)
        }

        entries.popUp(from: Self.opener(width: 80), openedWith: .keyboard)

        let listWidth = entries.menu(under: PickerFixture.aqua).size.width
        #expect(presented?.anchor == "record")
        #expect(presented?.origin == NSPoint(x: 80 - listWidth, y: 0))
    }

    /// Landing the first entry under a heading would lift the list by the heading's height.
    @Test func aListWithAHeadingOnTopOpensUnlitForTheKeyboard() {
        let entries = Self.entries()
        entries.selection = ""
        var presented: (anchor: NSMenuItem?, origin: NSPoint)?
        entries.present = { _, anchor, origin, _ in presented = (anchor, origin) }

        entries.popUp(from: Self.opener(width: 80), openedWith: .keyboard)

        let listWidth = Self.menu(of: entries).size.width
        #expect(presented?.anchor == nil)
        #expect(presented?.origin == NSPoint(x: 80 - listWidth, y: 0))
    }

    /// AppKit widens a menu a pop-up owns; this one is popped by hand, so it has to be said.
    @Test func theListIsNeverNarrowerThanTheOpener() {
        let entries = Self.entries()
        entries.present = { _, _, _, _ in }

        entries.popUp(from: Self.opener(width: 220), openedWith: .pointer)

        #expect(Self.menu(of: entries).minimumWidth == 220)
    }

    @Test func theListPoppedIsBuiltForTheOpenersAppearance() {
        let entries = Self.entries()
        var presented: NSMenu?
        entries.present = { menu, _, _, _ in presented = menu }
        let opener = Self.opener()
        opener.appearance = NSAppearance(named: .darkAqua)

        entries.popUp(from: opener, openedWith: .pointer)

        #expect(presented === entries.menu(under: NSAppearance(named: .darkAqua)!))
        #expect(presented !== Self.menu(of: entries))
    }

    // MARK: -

    private static func entries(_ groups: [ActionPicker.Group] = PickerFixture.groups) -> EntriesMenu {
        let entries = EntriesMenu()
        entries.groups = groups
        entries.selection = "copy"
        return entries
    }

    private static let headedBelowTheTop = [
        ActionPicker.Group(header: nil, entries: [
            ActionPicker.Entry(id: "record", name: "Key Combination…", keycap: nil),
        ]),
    ] + PickerFixture.groups

    private static func menu(of entries: EntriesMenu) -> NSMenu {
        entries.menu(under: PickerFixture.aqua)
    }

    private static func opener(width: CGFloat = 80) -> NSView {
        let opener = Flipped(frame: NSRect(x: 0, y: 0, width: width, height: 24))
        opener.appearance = PickerFixture.aqua
        return opener
    }

    private final class Flipped: NSView {
        override var isFlipped: Bool { true }
    }

    private static func ticked(in menu: NSMenu) -> [String] {
        menu.items.filter { $0.state == .on }.compactMap { $0.representedObject as? String }
    }

    private static func item(_ id: String, in menu: NSMenu) -> NSMenuItem? {
        menu.items.first { ($0.representedObject as? String) == id }
    }

    private static func keycap(of item: NSMenuItem) -> Data? {
        item.attributedTitle?.keycapPixels()
    }
}
