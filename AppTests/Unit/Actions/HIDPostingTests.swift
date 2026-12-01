import AppKit
import CoreGraphics
import IOKit.hidsystem
import Testing

/// How each key or button is built as the events macOS carries, made and never posted.
@MainActor
@Suite struct HIDPostingTests {
    @Test func aKeyCombinationIsAKeyEventPerKeystroke() {
        let combination = KeyCombination(key: 9, modifiers: [.shift, .command])

        let events = HIDPosting.events(for: .keyCombination(combination), isDown: true, from: nil)

        #expect(events.map { $0.getIntegerValueField(.keyboardEventKeycode) }
            == combination.pressing.map { Int64($0.key) })
        #expect(events.map(\.flags) == combination.pressing.map(\.flags))
        #expect(events.map(\.type) == [.flagsChanged, .flagsChanged, .keyDown])
    }

    /// A modifier released with its flag still set reads to another process as still held.
    @Test(arguments: KeyOrButton.ModifierKey.allCases)
    func aLoneModifierGoesDownWithItsFlagAndComesUpWithNone(modifier: KeyOrButton.ModifierKey) throws {
        let downs = HIDPosting.events(for: .modifier(modifier), isDown: true, from: nil)
        let ups = HIDPosting.events(for: .modifier(modifier), isDown: false, from: nil)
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

        let down = try #require(HIDPosting.events(for: .mediaKey(key), isDown: true, from: nil).first)
        let up = try #require(HIDPosting.events(for: .mediaKey(key), isDown: false, from: nil).first)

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
        let down = try #require(HIDPosting.events(for: .middleButton, isDown: true, from: nil).first)
        let up = try #require(HIDPosting.events(for: .middleButton, isDown: false, from: nil).first)

        #expect(down.type == .otherMouseDown)
        #expect(up.type == .otherMouseUp)
        #expect([down, up].allSatisfy { $0.getIntegerValueField(.mouseEventButtonNumber) == 2 })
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
