/// Whether `condition` comes true within the time a change takes to arrive, asked again until it
/// does. A claim that never comes true fails rather than hangs.
@MainActor
func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}
