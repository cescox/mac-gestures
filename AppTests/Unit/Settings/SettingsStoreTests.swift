import Foundation
import Testing

/// The owner: one live `Settings`, saved on every change, a key at a time. What is pinned here is
/// whether to write, and what an unreadable value loads as.
@MainActor
@Suite struct SettingsStoreTests {
    // MARK: - Loading

    @Test func loadingWithNothingStoredReturnsDefaults() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore(defaults: suite.defaults).settings == Settings())
    }

    /// `defaults write` stores a string unless given a type flag; that must read as the default,
    /// not as zero.
    @Test func aValueStoredWithTheWrongTypeReadsAsItsDefault() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set("not a number", forKey: "togetherInterval")

        #expect(SettingsStore(defaults: suite.defaults).settings.recognition.togetherInterval
            == RecognitionSettings().togetherInterval)
    }

    /// A key apiece: an untouched threshold keeps its shipped value beside changed ones, and one
    /// added by a later version arrives defaulted.
    @Test func aPartlyStoredDomainKeepsWhatIsThereAndDefaultsTheRest() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(0.5, forKey: "multiTapInterval")

        let loaded = SettingsStore(defaults: suite.defaults).settings

        #expect(loaded.recognition.multiTapInterval == 0.5)
        #expect(loaded.recognition.togetherInterval == RecognitionSettings().togetherInterval)
        #expect(loaded.isOn == Settings().isOn)
    }

    /// Never through the accessor that answers zero for an unset key: a zero width is a guard that
    /// is on and catches nothing.
    @Test func anUnsetGuardWidthLoadsAsShippedRatherThanZero() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(true, forKey: "isPalmGuardOn")

        let loaded = SettingsStore(defaults: suite.defaults).settings

        #expect(loaded.recognition.isPalmGuardOn == true)
        #expect(loaded.recognition.palmGuardWidth == RecognitionSettings().palmGuardWidth)
    }

    /// A build without the switch left no key behind, so its taps keep reading the same.
    @Test func anUnsetMultipleTapsSwitchLoadsAsOn() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.set(0.5, forKey: "multiTapInterval")

        let loaded = SettingsStore(defaults: suite.defaults).settings

        #expect(loaded.recognition.isMultiTapOn)
        #expect(loaded.recognition.multiTapInterval == 0.5)
    }

    // MARK: - Saving

    /// Reading and writing name each key separately; only this catches them disagreeing.
    @Test func aChangeIsSavedAndLoadsBackUnchanged() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(defaults: suite.defaults)

        var changed = Settings()
        changed.recognition.togetherInterval = 0.1
        changed.recognition.tapWindow = 0.3
        changed.recognition.drift = 12
        changed.recognition.isMultiTapOn = false
        changed.recognition.multiTapInterval = 0.5
        changed.recognition.isPalmGuardOn = true
        changed.recognition.palmGuardWidth = 4
        changed.isOn = false
        changed.isLogging = false
        store.settings = changed

        #expect(SettingsStore(defaults: suite.defaults).settings == changed)
    }

    @Test func loadingDoesNotWriteBackWhatWasJustRead() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        _ = SettingsStore(defaults: suite.defaults)

        #expect(suite.stored.isEmpty)
    }

    // MARK: - What is written

    /// The one default about the person rather than the build: a recording is a record of their
    /// hands.
    @Test func recordingIsOffUntilSomebodySwitchesItOn() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        #expect(SettingsStore(defaults: suite.defaults).settings.isRecording == false)
    }

    /// The other keys were never written at all, so a slider dragged on every tick does not carry
    /// them along.
    @Test func onlyTheChangedKeyIsWritten() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(defaults: suite.defaults)

        var changed = Settings()
        changed.recognition.multiTapInterval = 0.5
        store.settings = changed

        #expect(suite.stored.keys.sorted() == ["multiTapInterval"])
    }

    /// A `Binding` can reassign a struct in place when nothing changed; that must store nothing.
    @Test func writingAnUnchangedValueDoesNothing() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        let store = SettingsStore(defaults: suite.defaults)

        store.settings = Settings()

        #expect(suite.stored.isEmpty)
    }
}
