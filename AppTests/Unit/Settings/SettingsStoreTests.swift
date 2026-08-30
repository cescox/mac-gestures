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
        let suite = Suite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore.load(from: suite.defaults) == Settings())
    }

    /// `defaults write` stores a string unless given a type flag; that must read as the default,
    /// not as zero.
    @Test func aValueStoredWithTheWrongTypeReadsAsItsDefault() {
        let suite = Suite.fresh()
        defer { suite.remove() }
        suite.defaults.set("not a number", forKey: "togetherInterval")

        #expect(SettingsStore.load(from: suite.defaults).thresholds.togetherInterval
            == Thresholds().togetherInterval)
    }

    /// A key apiece: an untouched threshold keeps its shipped value beside changed ones, and one
    /// added by a later version arrives defaulted.
    @Test func aPartlyStoredDomainKeepsWhatIsThereAndDefaultsTheRest() {
        let suite = Suite.fresh()
        defer { suite.remove() }
        suite.defaults.set(0.5, forKey: "multiTapInterval")

        let loaded = SettingsStore.load(from: suite.defaults)

        #expect(loaded.thresholds.multiTapInterval == 0.5)
        #expect(loaded.thresholds.togetherInterval == Thresholds().togetherInterval)
        #expect(loaded.isOn == Settings().isOn)
    }

    // MARK: - Saving

    /// Reading and writing name each key separately; only this catches them disagreeing.
    @Test func aChangeIsSavedAndLoadsBackUnchanged() {
        let suite = Suite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(
            defaults: suite.defaults, loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })

        var changed = Settings()
        changed.thresholds.togetherInterval = 0.1
        changed.thresholds.durationCap = 0.3
        changed.thresholds.travelCap = 12
        changed.thresholds.multiTapInterval = 0.5
        changed.isOn = false
        changed.isLogging = false
        store.settings = changed

        #expect(SettingsStore.load(from: suite.defaults) == changed)
    }

    @Test func loadingDoesNotWriteBackWhatWasJustRead() {
        let suite = Suite.fresh()
        defer { suite.remove() }

        _ = SettingsStore(
            defaults: suite.defaults, loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
            pushLogging: { _ in }, pushRecording: { _ in })

        #expect(suite.stored.isEmpty)
    }

    // MARK: - Pushing

    @Test func eachIsToldOnlyWhenItsOwnValueChanges() {
        let suite = Suite.fresh()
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
        let suite = Suite.fresh()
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
        let suite = Suite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore.load(from: suite.defaults).isRecording == false)
    }

    /// The engine is told rather than asked: nothing in it reads a store.
    @Test func changingTheThresholdsPushesTheNewValue() {
        let suite = Suite.fresh()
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

    @Test func switchingTheAppOffTellsOnlyListening() {
        let suite = Suite.fresh()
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

    /// A `Binding` can reassign a struct in place when nothing changed; that must store nothing.
    @Test func writingAnUnchangedValueDoesNothing() {
        let suite = Suite.fresh()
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

    // MARK: - A domain of its own

    /// A `UserDefaults` nobody else shares, and the name needed to read it back and tear it down.
    private struct Suite {
        let name: String
        let defaults: UserDefaults

        static func fresh() -> Suite {
            let name = "SettingsStoreTests-\(UUID().uuidString)"
            return Suite(name: name, defaults: UserDefaults(suiteName: name)!)
        }

        /// Only this suite's keys: `dictionaryRepresentation()` includes the machine's globals.
        var stored: [String: Any] {
            UserDefaults.standard.persistentDomain(forName: name) ?? [:]
        }

        func remove() {
            UserDefaults.standard.removePersistentDomain(forName: name)
        }
    }
}
