import Testing

/// What onboarding's permission step lists from macOS 27.3: the way to the permission, or, after
/// Choose Apps, taking the app off the list first.
@MainActor @Suite struct PermissionStepTests {
    @Test(arguments: [PermissionAnswer.missing, .allowed])
    func theWayIsAddingThenOverriding(answer: PermissionAnswer) {
        #expect(PermissionStep.listed(after: answer) == [.add, .override])
    }

    /// The app is on macOS's list already, so + offers it no more until it is removed.
    @Test func afterChooseAppsTheAppIsRemovedFirst() {
        #expect(PermissionStep.listed(after: .chosenAppsOnly) == [.remove])
    }
}
