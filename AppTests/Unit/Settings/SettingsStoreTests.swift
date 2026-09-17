import Foundation
import Testing
import struct Recognition.Thresholds

/// The owner: one live `Settings`, saved on every change and pushed to whoever holds each value.
/// `push` stands in for the engine. Each test uses its own defaults suite, never the standard
/// domain, which would change the settings of the app installed on this machine.
@MainActor
@Suite struct SettingsStoreTests {
    // MARK: - Loading

    @Test func loadingWithNothingStoredReturnsDefaults() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore.load(from: suite.defaults) == Settings())
    }

    /// `defaults write` stores a string unless given a type flag; that must read as the default,
    /// not as zero.
    @Test func aValueStoredWithTheWrongTypeReadsAsItsDefault() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set("not a number", forKey: "togetherInterval")

        #expect(SettingsStore.load(from: suite.defaults).thresholds.togetherInterval
            == Thresholds().togetherInterval)
    }

    /// A key apiece: an untouched threshold keeps its shipped value beside changed ones, and one
    /// added by a later version arrives defaulted.
    @Test func aPartlyStoredDomainKeepsWhatIsThereAndDefaultsTheRest() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(0.5, forKey: "multiTapInterval")

        let loaded = SettingsStore.load(from: suite.defaults)

        #expect(loaded.thresholds.multiTapInterval == 0.5)
        #expect(loaded.thresholds.togetherInterval == Thresholds().togetherInterval)
        #expect(loaded.isOn == Settings().isOn)
    }

    /// Never through the accessor that answers zero for an unset key: a zero width is a guard that
    /// is on and catches nothing.
    @Test func anUnsetGuardWidthLoadsAsShippedRatherThanZero() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(true, forKey: "isPalmGuardOn")

        let loaded = SettingsStore.load(from: suite.defaults)

        #expect(loaded.thresholds.isPalmGuardOn == true)
        #expect(loaded.thresholds.palmGuardWidth == 7)
    }

    /// A build without the switch left no key behind, so its taps keep reading the same.
    @Test func anUnsetMultipleTapsSwitchLoadsAsOn() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(0.5, forKey: "multiTapInterval")

        let loaded = SettingsStore.load(from: suite.defaults)

        #expect(loaded.thresholds.isMultiTapOn)
        #expect(loaded.thresholds.multiTapInterval == 0.5)
    }

    // MARK: - Saving

    /// Reading and writing name each key separately; only this catches them disagreeing.
    @Test func aChangeIsSavedAndLoadsBackUnchanged() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(
            defaults: suite.defaults, loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })

        var changed = Settings()
        changed.thresholds.togetherInterval = 0.1
        changed.thresholds.durationCap = 0.3
        changed.thresholds.travelCap = 12
        changed.thresholds.isMultiTapOn = false
        changed.thresholds.multiTapInterval = 0.5
        changed.thresholds.isPalmGuardOn = true
        changed.thresholds.palmGuardWidth = 4
        changed.isOn = false
        changed.isLogging = false
        store.settings = changed

        #expect(SettingsStore.load(from: suite.defaults) == changed)
    }

    @Test func loadingDoesNotWriteBackWhatWasJustRead() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        _ = SettingsStore(
            defaults: suite.defaults, loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })

        #expect(suite.stored.isEmpty)
    }

    // MARK: - Pushing

    @Test func eachIsToldOnlyWhenItsOwnValueChanges() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var thresholdPushes = 0
        var loggingPushes: [Bool] = []
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { _ in thresholdPushes += 1 },
            pushOn: { _ in },
            pushLogging: { loggingPushes.append($0) },
            pushRecording: { _ in }
        )

        var changed = Settings()
        changed.thresholds.multiTapInterval = 0.5
        store.settings = changed

        #expect(thresholdPushes == 1)
        #expect(loggingPushes.isEmpty)

        changed.isLogging = false
        store.settings = changed

        #expect(thresholdPushes == 1)
        #expect(loggingPushes == [false])
    }

    @Test func switchingRecordingOnTellsOnlyTheRecording() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var loggingPushes = 0
        var recordingPushes: [Bool] = []
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { _ in },
            pushOn: { _ in },
            pushLogging: { _ in loggingPushes += 1 },
            pushRecording: { recordingPushes.append($0) }
        )

        var changed = Settings()
        changed.isRecording = true
        store.settings = changed

        #expect(recordingPushes == [true])
        #expect(loggingPushes == 0)
    }

    /// The one default about the person rather than the build: a recording is a record of their
    /// hands.
    @Test func recordingIsOffUntilSomebodySwitchesItOn() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore.load(from: suite.defaults).isRecording == false)
    }

    /// The engine is told rather than asked: nothing in it reads a store.
    @Test func changingTheThresholdsPushesTheNewValue() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var pushed: Thresholds?
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { pushed = $0 },
            pushOn: { _ in },
            pushLogging: { _ in },
            pushRecording: { _ in }
        )

        var changed = Settings()
        changed.thresholds.multiTapInterval = 0.5
        store.settings = changed

        #expect(pushed?.multiTapInterval == 0.5)
    }

    @Test func switchingMultipleTapsOffPushesTheWholeThresholds() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var pushed: Thresholds?
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { pushed = $0 },
            pushOn: { _ in },
            pushLogging: { _ in },
            pushRecording: { _ in }
        )

        var changed = Settings()
        changed.thresholds.isMultiTapOn = false
        store.settings = changed

        #expect(pushed == changed.thresholds)
        #expect(suite.stored.keys.sorted() == ["isMultiTapOn"])
    }

    @Test func switchingTheAppOffTellsOnlyListening() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var thresholdPushes = 0
        var onPushes: [Bool] = []
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { _ in thresholdPushes += 1 },
            pushOn: { onPushes.append($0) },
            pushLogging: { _ in },
            pushRecording: { _ in }
        )

        var changed = Settings()
        changed.isOn = false
        store.settings = changed

        #expect(onPushes == [false])
        #expect(thresholdPushes == 0)
    }

    /// The other keys were never written at all, so a slider dragged on every tick does not carry
    /// them along.
    @Test func onlyTheChangedKeyIsWritten() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(
            defaults: suite.defaults, loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })

        var changed = Settings()
        changed.thresholds.multiTapInterval = 0.5
        store.settings = changed

        #expect(suite.stored.keys.sorted() == ["multiTapInterval"])
    }

    /// A `Binding` can reassign a struct in place when nothing changed; that must store nothing.
    @Test func writingAnUnchangedValueDoesNothing() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        var pushed = false
        let store = SettingsStore(
            defaults: suite.defaults,
            loaded: Settings(),
            pushThresholds: { _ in pushed = true },
            pushOn: { _ in },
            pushLogging: { _ in },
            pushRecording: { _ in }
        )

        store.settings = Settings()

        #expect(!pushed)
        #expect(suite.stored.isEmpty)
    }
}
