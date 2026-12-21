import Testing
import Recognition
@testable import Trackpads

/// What `Assembly` wires between the app's objects: one moved, another seen to follow.
@MainActor
@Suite struct AssemblyTests {
    @Test func theSwitchInTheStoreReachesListening() async {
        let app = AppParts(isOn: true)
        defer { app.remove() }

        app.settingsStore.settings.isOn = false
        #expect(await eventually { !app.listening.isOn })

        app.settingsStore.settings.isOn = true
        #expect(await eventually { app.listening.isOn })
    }

    @Test func theLoggingSwitchInTheStoreReachesTheLog() async {
        let log = DebugLog { _ in }
        let tools = DebugTools(
            log: log, recording: nil, summary: DebugSummary(), marker: RecordingMarker(marking: nil))
        let app = AppParts(debugTools: tools)
        defer { app.remove() }
        #expect(log.isOn)

        app.settingsStore.settings.isLogging = false
        #expect(await eventually { !log.isOn })

        log.isOn = true
        app.settingsStore.settings.isRecording = true
        await waitForTheNextTurns()
        #expect(log.isOn)
    }

    @Test func theMultipleTapsSwitchInTheStoreReachesTheBindings() {
        let app = AppParts()
        defer { app.remove() }
        let double = Gesture.tap(fingers: 3, count: 2)
        app.boundActions[double] = .middleClick

        app.settingsStore.settings.recognition.isMultiTapOn = false
        #expect(app.boundActions.status(of: double) == .hidden)

        app.settingsStore.settings.recognition.isMultiTapOn = true
        #expect(app.boundActions.status(of: double) == .running(.middleClick))
    }

    @Test func aBoundSwipeReachesTheMonitor() async {
        let app = AppParts()
        defer { app.remove() }
        #expect(app.assembly.trackpadMonitor.claims.scrolls.isEmpty)

        app.boundActions[.swipe(fingers: 3, .left)] = .middleClick
        #expect(await eventually { app.assembly.trackpadMonitor.claims.scrolls == [3] })

        app.boundActions[.swipe(fingers: 3, .left)] = nil
        #expect(await eventually { app.assembly.trackpadMonitor.claims.scrolls.isEmpty })
    }

    @Test func aBoundClickReachesTheMonitor() async {
        let app = AppParts()
        defer { app.remove() }
        #expect(app.assembly.trackpadMonitor.claims.presses.isEmpty)

        app.boundActions[.click(fingers: 4)] = .middleClick
        #expect(await eventually { app.assembly.trackpadMonitor.claims.presses == [4] })
        #expect(app.assembly.trackpadMonitor.claims.scrolls.isEmpty)

        app.boundActions[.click(fingers: 4)] = nil
        #expect(await eventually { app.assembly.trackpadMonitor.claims.presses.isEmpty })
    }

    @Test func aFiredGestureReachesTheHistoryAndIsRun() {
        let app = AppParts()
        defer { app.remove() }
        let gesture = Gesture.tap(fingers: 4, count: 1)
        app.boundActions[gesture] = .middleClick

        app.assembly.heard(.fired(gesture, at: 0))

        #expect(app.assembly.gestureHistory.total == 1)
        #expect(app.posting.posted == [.press(.middleButton), .release(.middleButton)])
    }

    /// While onboarding has the keyboard a gesture acts on nothing, but an end always passes: a
    /// button held down as onboarding came forward would otherwise stay down.
    @Test func onlyAnEndPassesWhileOnboardingIsInFront() {
        let move = Gesture.move(fingers: 3)
        let at = Position(x: 20, y: 20)
        let finger = Contact(
            id: 1, trackpad: TrackpadNumber(value: 1), size: .anyTrackpad, origin: at, position: at,
            landed: 0, lifted: nil, travel: 0)
        let hand = Stroke(contacts: [finger], tapWindowCloses: Instant(0) + Thresholds().tapWindow)
        let held: [GestureEvent] = [
            .tapped(hand, at: 0),
            .strayed(hand, at: 0),
            .clicked([finger], at: 0),
            .fired(.tap(fingers: 3, count: 1), at: 0),
            .began(move, hand, by: Slide(Displacement(dx: 1, dy: 0), since: 0), at: 0),
            .moved(move, 1, by: Displacement(dx: 1, dy: 0), at: 0),
        ]

        #expect(Assembly.passes(.ended(move, 1, at: 0), whileOnboardingIsInFront: true))
        for event in held {
            #expect(!Assembly.passes(event, whileOnboardingIsInFront: true), "\(event)")
            #expect(Assembly.passes(event, whileOnboardingIsInFront: false), "\(event)")
        }
    }

    /// The updater, the idle reading and the clock meet in the assembly, and so does whether a
    /// window is open; with none open, an update installs once the Mac is idle.
    @Test func aDownloadedUpdateInstallsOnceTheMacIsIdle() async {
        let app = AppParts(secondsIdle: Updates.idleBeforeInstalling)
        defer { app.remove() }

        app.updater.download()
        await app.installClock.fire()

        #expect(app.updater.installs == 1)
    }

    @Test func aFiredGestureReachesTheDebugToolsToo() {
        var logged: [String] = []
        let summary = DebugSummary()
        let tools = DebugTools(
            log: DebugLog { logged.append($0) }, recording: nil, summary: summary,
            marker: RecordingMarker(marking: nil))
        let app = AppParts(debugTools: tools)
        defer { app.remove() }
        let gesture = Gesture.tap(fingers: 4, count: 1)

        app.assembly.heard(.fired(gesture, at: 0))

        #expect(logged.contains { $0.contains("\(gesture)") })
        #expect(summary.lines(state: .watching, attached: []).lastGesture != nil)
    }

    /// Two reads back to back are two shapes: the second is not folded into the first.
    @Test func twoTrackpadEventsReadBackToBackEachGetTheirOwnContactLine() {
        var logged: [String] = []
        let tools = DebugTools(
            log: DebugLog { logged.append($0) }, recording: nil, summary: DebugSummary(),
            marker: RecordingMarker(marking: nil))
        let app = AppParts(debugTools: tools)
        defer { app.remove() }
        let monitor = app.assembly.trackpadMonitor

        monitor.hear(.touches([Self.touch(1)]), at: 1.25)
        monitor.hear(.touches([Self.touch(1), Self.touch(2)]), at: 1.5)

        let glass = logged.filter { $0.hasPrefix("trackpad ") && $0.contains("t=") }
        #expect(glass.count == 2)
        #expect(glass.first?.contains("t=1.250") == true)
        #expect(glass.last?.contains("t=1.500") == true)
    }

    /// When the clock moves the engine on at a deadline, the glass is logged at that instant.
    @Test func aTapSettlingAtADeadlineGetsItsContactLineAtTheDeadline() async throws {
        var logged: [String] = []
        let tools = DebugTools(
            log: DebugLog { logged.append($0) }, recording: nil, summary: DebugSummary(),
            marker: RecordingMarker(marking: nil))
        let app = AppParts(debugTools: tools)
        defer { app.remove() }
        let monitor = app.assembly.trackpadMonitor

        // A resting finger keeps the lifted one able to come back.
        monitor.hear(.touches([Self.touch(4)]), at: 0)
        monitor.hear(.touches([Self.touch(4), Self.touch(1)]), at: 1)
        monitor.hear(.touches([Self.touch(4), Self.touch(1, .ended)]), at: 1.05)
        let wait = try #require(app.deadlines.seconds)
        let before = logged.count
        await app.deadlines.fire()

        let line = try #require(logged.dropFirst(before).first { $0.hasPrefix("trackpad ") })
        #expect(line.contains(String(format: "t=%.3f", 1.05 + wait)))
        #expect(line.contains("@1 down") && !line.contains("@2 "))
        #expect(logged.dropFirst(before).contains { $0.contains("tap  1F") })
    }

    private static func touch(_ identity: Int, _ phase: Touch.Phase = .began) -> Touch {
        Touch(
            identity: identity, trackpad: 1, point: Point(x: 0.2 * Double(identity), y: 0.5),
            phase: phase, size: .anyTrackpad)
    }

    @Test func aSwipeBoundAtTheLastLaunchReachesTheMonitorAtOnce() {
        let domains = Domains()
        domains.boundActions()[.swipe(fingers: 3, .left)] = .middleClick

        let app = AppParts(domains: domains)
        defer { app.remove() }

        #expect(app.assembly.trackpadMonitor.claims.scrolls == [3])
    }
}
