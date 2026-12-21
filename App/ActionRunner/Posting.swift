import CoreGraphics
import Foundation

/// The door out of the app that every action leaves through. A key or button is pressed and
/// released, so the same two calls hold a key down for as long as something lasts. Never blocks: a
/// click's action runs inside the event tap's callback, which the window server waits on.
@MainActor
protocol Posting {
    /// Puts that key or button down, and leaves it down until it is released.
    func press(_ keyOrButton: KeyOrButton)
    /// Lets go of that key or button.
    func release(_ keyOrButton: KeyOrButton)
    /// Moves the pointer by `delta` points, y downwards, with that button held down.
    func drag(_ keyOrButton: KeyOrButton, by delta: CGVector)
    /// The ordinary button pressed and released where the pointer is: the click macOS makes of a
    /// trackpad press, posted back where the app took the press.
    func click()
    /// Launches the application at that file address.
    func openApp(at url: URL)
    /// Opens a web address in whatever is set to open it.
    func open(_ url: URL)
    /// Runs one of the person's own Shortcuts.
    func runShortcut(named name: String)
}
