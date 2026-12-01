import AppKit
import Testing

/// Puts a window on screen, because a sheet cannot be raised over one that is not; each test closes
/// it before it ends.
@MainActor @Suite struct OnboardingSheetTests {
    /// Left to its hosting controller the sheet would jump to the new height on the next layout,
    /// while the step's text was still sliding.
    @Test func theSheetMovesToTheNextStepsHeight() async throws {
        let app = AppParts()
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        let window = app.newWindow()
        let parent = try #require(window.window)
        defer { parent.close() }
        OnboardingSheet.raise(onboarding, over: window)
        let sheet = try #require(parent.attachedSheet)
        let before = sheet.frame.height
        let resizes = Resizes(of: sheet)

        onboarding.skip()
        let skipped = Date.now
        #expect(await eventually { resizes.haveSettled }, "the sheet never settled")

        // Timed, not sampled for heights in between: a slow Mac draws no frame inside the
        // movement, but no Mac reaches the end of a movement before its duration has passed.
        let after = sheet.frame.height
        #expect(after != before, "the sheet kept the first step's height")
        let arrived = try #require(resizes.all.first { $0.height == after }).at
        #expect(
            arrived.timeIntervalSince(skipped) > OnboardingSheet.advancing / 2,
            "the sheet jumped to the next step's height")
    }

    /// Once onboarding ends the hosting view sizes the window to what the sheet shows; were that
    /// nothing, the sheet would shrink before its fade began.
    @Test func theSheetLeavesWithItsLastStep() async throws {
        let app = AppParts()
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        let host = app.newWindow().host(OnboardingSheet(onboarding: onboarding) { _ in })
        let unbounded = CGSize(width: CGFloat.infinity, height: .infinity)
        while onboarding.step != .finish { onboarding.skip() }
        let shown = host.sizeThatFits(in: unbounded)

        _ = onboarding.finish()
        try await Task.sleep(for: .milliseconds(50))

        #expect(onboarding.step == nil)
        #expect(host.sizeThatFits(in: unbounded) == shown)
    }
}

/// Records each height a window is given and when, from the moment it is made until it is freed.
@MainActor private final class Resizes {
    private(set) var all: [(at: Date, height: CGFloat)] = []
    private var watching: NSObjectProtocol?

    init(of window: NSWindow) {
        watching = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: window, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.all.append((.now, window.frame.height)) }
        }
    }

    isolated deinit { watching.map(NotificationCenter.default.removeObserver) }

    /// Whether it has been resized and then left alone for longer than a frame takes.
    var haveSettled: Bool { all.last.map { Date.now.timeIntervalSince($0.at) > 0.1 } ?? false }
}
