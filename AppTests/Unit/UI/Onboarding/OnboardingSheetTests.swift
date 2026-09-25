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

        onboarding.skip()
        var heights: Set<CGFloat> = [before]
        for _ in 0..<60 {
            try? await Task.sleep(for: .milliseconds(5))
            heights.insert(sheet.frame.height)
        }

        let after = sheet.frame.height
        #expect(after != before, "the sheet kept the first step's height")
        let between = heights.filter { $0 > min(before, after) && $0 < max(before, after) }
        #expect(!between.isEmpty, "the sheet jumped from one height to the other")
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
