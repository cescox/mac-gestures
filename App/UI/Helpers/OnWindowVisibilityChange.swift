import AppKit
import SwiftUI

extension View {
    /// Tells `perform` whether any of this view's window can be seen: false while it is on another
    /// desktop, minimised, wholly covered, or the view is in no window. A window out of sight is
    /// still laid out on every change its views observe, so a live drawing there costs as much.
    func onWindowVisibilityChange(_ perform: @escaping (Bool) -> Void) -> some View {
        background(WindowVisibilityProbe(perform: perform))
    }
}

/// An empty view that reports its window's occlusion state, which only AppKit knows.
private struct WindowVisibilityProbe: NSViewRepresentable {
    let perform: (Bool) -> Void

    func makeNSView(context: Context) -> Probe { Probe(perform: perform) }

    func updateNSView(_ probe: Probe, context: Context) { probe.perform = perform }

    final class Probe: NSView {
        var perform: (Bool) -> Void
        private var observation: NSObjectProtocol?

        init(perform: @escaping (Bool) -> Void) {
            self.perform = perform
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observation.map(NotificationCenter.default.removeObserver)
            observation = window.map { window in
                NotificationCenter.default.addObserver(
                    forName: NSWindow.didChangeOcclusionStateNotification, object: window,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.report() }
                }
            }
            // On the next turn: a view joins its window inside SwiftUI's update, where state may
            // not change.
            DispatchQueue.main.async { [weak self] in self?.report() }
        }

        private func report() {
            perform(window?.occlusionState.contains(.visible) ?? false)
        }

        isolated deinit {
            observation.map(NotificationCenter.default.removeObserver)
        }
    }
}
