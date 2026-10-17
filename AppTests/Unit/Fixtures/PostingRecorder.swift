import Foundation

/// The door out of the app, replaced by somewhere to write down what went through it.
@MainActor
final class PostingRecorder: Posting {
    enum Post: Equatable {
        case press(KeyOrButton)
        case release(KeyOrButton)
    }

    private(set) var posted: [Post] = []
    private(set) var appsOpened: [URL] = []
    private(set) var addressesOpened: [URL] = []
    private(set) var shortcutsRun: [String] = []

    var isEmpty: Bool {
        posted.isEmpty && appsOpened.isEmpty && addressesOpened.isEmpty && shortcutsRun.isEmpty
    }

    func press(_ keyOrButton: KeyOrButton) { posted.append(.press(keyOrButton)) }
    func release(_ keyOrButton: KeyOrButton) { posted.append(.release(keyOrButton)) }
    func openApp(at url: URL) { appsOpened.append(url) }
    func open(_ url: URL) { addressesOpened.append(url) }
    func runShortcut(named name: String) { shortcutsRun.append(name) }
}
