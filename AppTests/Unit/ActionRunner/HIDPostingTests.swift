import AppKit
import CoreGraphics
import IOKit.hidsystem
import Testing
import Trackpads

/// How each key or button is built as the events macOS carries, made and never posted.
@MainActor
@Suite struct HIDPostingTests {
    @Test func aKeyCombinationIsAKeyEventPerKeystroke() {
        let combination = KeyCombination(key: 9, modifiers: [.shift, .command])

        let events = HIDPosting.events(for: .keyCombination(combination), isDown: true, at: .zero, flags: [], from: nil)

        #expect(events.map { $0.getIntegerValueField(.keyboardEventKeycode) }
            == combination.pressing.map { Int64($0.key) })
        #expect(events.map(\.flags) == combination.pressing.map(\.flags))
        #expect(events.map(\.type) == [.flagsChanged, .flagsChanged, .keyDown])
    }

    /// A modifier released with its flag still set reads to another process as still held.
    @Test(arguments: KeyOrButton.ModifierKey.allCases)
    func aLoneModifierGoesDownWithItsFlagAndComesUpWithNone(modifier: KeyOrButton.ModifierKey) throws {
        let downs = HIDPosting.events(for: .modifier(modifier), isDown: true, at: .zero, flags: [], from: nil)
        let ups = HIDPosting.events(for: .modifier(modifier), isDown: false, at: .zero, flags: [], from: nil)
        let down = try #require(downs.first)
        let up = try #require(ups.first)

        #expect(downs.count == 1 && ups.count == 1)
        #expect(down.getIntegerValueField(.keyboardEventKeycode) == up.getIntegerValueField(.keyboardEventKeycode))
        #expect(down.flags.contains(modifier.flag))
        #expect(up.flags.isDisjoint(with: Self.modifierFlags))
    }

    private static let modifierFlags: CGEventFlags = [
        .maskSecondaryFn, .maskControl, .maskAlternate, .maskShift, .maskCommand,
    ]

    @Test func aMediaKeyIsASystemDefinedEventCarryingItsTypeAndState() throws {
        let key = KeyOrButton.MediaKey.playPause

        let down = try #require(HIDPosting.events(for: .mediaKey(key), isDown: true, at: .zero, flags: [], from: nil).first)
        let up = try #require(HIDPosting.events(for: .mediaKey(key), isDown: false, at: .zero, flags: [], from: nil).first)

        for (event, state) in [(down, NX_KEYDOWN), (up, NX_KEYUP)] {
            let read = try #require(NSEvent(cgEvent: event))
            #expect(read.type == .systemDefined)
            #expect(read.subtype.rawValue == Int16(NX_SUBTYPE_AUX_CONTROL_BUTTONS))
            #expect(read.data1 >> 16 == Int(key.keyType))
            #expect(read.data1 >> 8 & 0xFF == Int(state))
        }
    }

    /// An other-mouse event carries no button of its own, so a receiver reads the number.
    @Test func theMiddleButtonCarriesItsNumber() throws {
        let down = try #require(HIDPosting.events(for: .middleButton, isDown: true, at: .zero, flags: [], from: nil).first)
        let up = try #require(HIDPosting.events(for: .middleButton, isDown: false, at: .zero, flags: [], from: nil).first)

        #expect(down.type == .otherMouseDown)
        #expect(up.type == .otherMouseUp)
        #expect([down, up].allSatisfy { $0.getIntegerValueField(.mouseEventButtonNumber) == 2 })
    }

    /// A freshly made event carries no modifiers, and Shift- or Option-drag is how the apps this is
    /// for switch between panning and rotating.
    @Test func theMiddleButtonCarriesTheModifiersHeldWhereThePointerIs() {
        let at = CGPoint(x: 120, y: 80)

        let events = [true, false].flatMap {
            HIDPosting.events(for: .middleButton, isDown: $0, at: at, flags: .maskShift, from: nil)
        }

        #expect(events.count == 2)
        #expect(events.allSatisfy { $0.flags.contains(.maskShift) && $0.location == at })
    }

    @Test func aDragMovesThePointerWithTheMiddleButtonHeld() throws {
        let to = CGPoint(x: 102.5, y: 49)

        let event = try #require(HIDPosting.dragEvent(
            holding: .middleButton, to: to, delta: (x: 2, y: -1), flags: .maskAlternate, from: nil))

        #expect(event.type == .otherMouseDragged)
        #expect(event.getIntegerValueField(.mouseEventButtonNumber) == 2)
        #expect(event.location == to)
        #expect(event.getIntegerValueField(.mouseEventDeltaX) == 2)
        #expect(event.getIntegerValueField(.mouseEventDeltaY) == -1)
        #expect(event.flags.contains(.maskAlternate))
    }

    /// An event's delta is whole points, and a slow drag moves less than one a frame.
    @Test func aSlowDragsFractionsAddUpToWholePoints() {
        var unsent = CGVector.zero

        let sent = (0 ..< 5).map { _ in HIDPosting.whole(CGVector(dx: 0.75, dy: -0.25), unsent: &unsent) }

        #expect(sent.map(\.x) == [0, 1, 1, 1, 0])
        #expect(sent.map(\.y) == [0, 0, 0, -1, 0])
    }

    /// A double click with the fingers stays a double click once the app posts it in macOS's place.
    @Test func macOSsClickIsTheOrdinaryButtonCountingItsClicks() {
        let at = CGPoint(x: 40, y: 30)

        let events = HIDPosting.clickEvents(at: at, count: 2, flags: .maskCommand, from: nil)

        #expect(events.map(\.type) == [.leftMouseDown, .leftMouseUp])
        #expect(events.allSatisfy {
            $0.getIntegerValueField(.mouseEventClickState) == 2 && $0.location == at
                && $0.flags.contains(.maskCommand)
        })
    }

    @Test func aClickInsideTheDoubleClickIntervalCountsAsTheNext() {
        var clicks = HIDPosting.ClickCount()

        #expect(clicks.next(at: 10, interval: 0.5) == 1)
        #expect(clicks.next(at: 10.3, interval: 0.5) == 2)
        #expect(clicks.next(at: 10.6, interval: 0.5) == 3)
        #expect(clicks.next(at: 11.2, interval: 0.5) == 1)
    }

    /// Unmarked, a click posted in macOS's place would be taken by the app's own filter as a new
    /// press.
    @Test func everyEventPostedIsMarkedAsTheApps() throws {
        let combination = KeyCombination(key: 9, modifiers: .command)
        let events = [KeyOrButton.keyCombination(combination), .modifier(.leftShift), .mediaKey(.mute), .middleButton]
            .flatMap { HIDPosting.events(for: $0, isDown: true, at: .zero, flags: [], from: nil) }
            + HIDPosting.clickEvents(at: .zero, count: 1, flags: [], from: nil)
            + [try #require(HIDPosting.dragEvent(
                holding: .middleButton, to: .zero, delta: (x: 1, y: 0), flags: [], from: nil))]

        #expect(events.count == 8)
        #expect(events.allSatisfy { $0.isPostedByTheApp })
    }

    /// A drag past the screen's edge leaves the pointer there, as a mouse does.
    @Test func aDragOffEveryDisplayStopsAtTheEdgeOfTheOneItLeft() {
        let displays = [CGRect(x: 0, y: 0, width: 1000, height: 800), CGRect(x: 1000, y: 0, width: 800, height: 600)]

        #expect(HIDPosting.clamped(CGPoint(x: 1200, y: 300), from: CGPoint(x: 990, y: 300), within: displays)
            == CGPoint(x: 1200, y: 300))
        #expect(HIDPosting.clamped(CGPoint(x: 1500, y: 700), from: CGPoint(x: 1500, y: 590), within: displays)
            == CGPoint(x: 1500, y: 599))
        #expect(HIDPosting.clamped(CGPoint(x: -20, y: 400), from: CGPoint(x: 5, y: 400), within: displays)
            == CGPoint(x: 0, y: 400))
    }

    // MARK: - A launch that fails

    @Test func anAppThatCannotBeOpenedIsReported() async {
        let missing = URL(fileURLWithPath: "/Applications/No Such App \(UUID()).app")

        let reported = await firstReport { report in
            HIDPosting(failed: { launch, _ in report(launch) }).openApp(at: missing)
        }

        #expect(reported == .app(missing))
    }

    /// Reported once the command ends, without waiting on it.
    @Test func aCommandThatExitsWithAnErrorIsReported() async {
        let reported = await firstReport { report in
            HIDPosting.run("/bin/sh", arguments: ["-c", "sleep 0.1; exit 3"], failed: report)
        }

        #expect(reported?.contains("3") == true)
    }

    @Test func aFailingCommandIsReportedWithWhatItSaid() async {
        let reported = await firstReport { report in
            HIDPosting.run(
                "/bin/sh", arguments: ["-c", "echo first >&2; echo Couldn\\'t find it >&2; exit 1"],
                failed: report)
        }

        #expect(reported == "exited with status 1: Couldn't find it")
    }

    /// Error output is read as it arrives, so a chatty command never blocks.
    @Test func aCommandThatSaysALotIsReportedWithItsLastLine() async {
        let reported = await firstReport { report in
            HIDPosting.run(
                "/bin/sh",
                arguments: ["-c", "yes said | head -c 200000 >&2; echo Couldn\\'t find it >&2; exit 1"],
                failed: report)
        }

        #expect(reported == "exited with status 1: Couldn't find it")
    }

    @Test func aCommandThatCannotStartIsReported() async {
        let reported = await firstReport { report in
            HIDPosting.run("/no/such/command/\(UUID())", arguments: [], failed: report)
        }

        #expect(reported != nil)
    }

    /// The first thing `start` reports, or nil once a red test has waited long enough. Generous,
    /// since only a failure waits it out: a slow runner takes more than a few seconds to start one.
    private func firstReport<Value: Sendable>(
        _ start: (@escaping @Sendable (Value) -> Void) -> Void
    ) async -> Value? {
        let (reports, continuation) = AsyncStream.makeStream(of: Value.self)
        start { continuation.yield($0) }
        Task {
            try? await Task.sleep(for: .seconds(30))
            continuation.finish()
        }
        for await report in reports { return report }
        return nil
    }
}
