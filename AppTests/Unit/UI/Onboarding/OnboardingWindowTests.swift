import AppKit
import SwiftUI
import Testing

/// Puts the window on screen without taking the foreground, which the suites running beside these
/// need; each test closes it before it ends. Awaited rather than pumped: a close lands on a later
/// turn of the main actor, which cannot run inside this one.
@MainActor @Suite struct OnboardingWindowTests {
    /// The point of the window: the frame is the same whatever a step shows, laid out, with the
    /// permission and without it.
    @Test(arguments: [false, true])
    func theWindowKeepsOneSizeOnEveryStep(allowed: Bool) async throws {
        let app = AppParts(allowed: allowed, automaticUpdates: nil)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        let shown = OnboardingWindow(onboarding, over: app.assembly, chooseActions: { _ in }) {}
        let window = try #require(shown.window)
        defer { window.close() }
        shown.showWindow(nil)

        for step in onboarding.steps {
            #expect(onboarding.step == step)
            try await Task.sleep(for: .milliseconds(50))
            window.contentView?.layoutSubtreeIfNeeded()
            #expect(
                window.contentRect(forFrameRect: window.frame).size == OnboardingWindow.size,
                "\(step) resized it")
            onboarding.next()
        }
    }

    /// Laid out at the window's width with its picture at full height, no step needs more height
    /// than the window has, however macOS has the permission given: one that did would squeeze
    /// its picture.
    @Test(arguments: [false, true], [Permission.Route.switchOn, .addAndOverride])
    func everyStepFitsTheWindow(allowed: Bool, route: Permission.Route) throws {
        let app = AppParts(allowed: allowed, route: route, automaticUpdates: nil)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        func neededHeight() -> CGFloat {
            NSHostingView(rootView: ShownStep(onboarding: onboarding, chooseActions: { _ in })
                .environment(app.assembly)
                .frame(width: OnboardingWindow.size.width)
                .fixedSize(horizontal: false, vertical: true))
                .fittingSize.height
        }

        for step in onboarding.steps {
            #expect(neededHeight() <= OnboardingWindow.size.height, "\(step) needs \(neededHeight())")
            if step == .firstGesture {
                onboarding.add(.middleClick)
                #expect(neededHeight() <= OnboardingWindow.size.height, "added needs \(neededHeight())")
            }
            onboarding.next()
        }
    }

    /// What VoiceOver and the Window menu call it: the step's own heading, following the step.
    @Test func theWindowIsNamedForTheStepItShows() async throws {
        let app = AppParts(allowed: false)
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        let shown = OnboardingWindow(onboarding, over: app.assembly, chooseActions: { _ in }) {}
        let window = try #require(shown.window)
        defer { window.close() }
        shown.showWindow(nil)

        #expect(await eventually { window.title.hasPrefix("Welcome") })
        onboarding.next()
        #expect(await eventually { window.title.hasPrefix("Allow ") })
    }

    /// Held as the assembly holds it, until it reports closing; then let go of, as the assembly
    /// does.
    @Test func theWindowClosesAndIsFreedOnceOnboardingEnds() async throws {
        let app = AppParts()
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        var shown: OnboardingWindow?
        weak var window: NSWindow?
        autoreleasepool {
            shown = OnboardingWindow(onboarding, over: app.assembly, chooseActions: { _ in }) {
                shown = nil
            }
            shown?.showWindow(nil)
            window = shown?.window
        }
        try #require(window?.isVisible == true)

        _ = onboarding.finish()

        #expect(await eventually { shown == nil })
        #expect(await eventually { window == nil })
    }

    /// Closed with its close button, it was not finished, so the next launch shows it again.
    @Test func closingTheWindowEarlyLeavesOnboardingOwed() async throws {
        let app = AppParts()
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        var closed = 0
        let shown = OnboardingWindow(onboarding, over: app.assembly, chooseActions: { _ in }) {
            closed += 1
        }
        shown.showWindow(nil)

        shown.close()

        #expect(await eventually { closed == 1 })
        #expect(app.owedOnboarding()?.isOwed == true)
    }
}
