import AppKit
import SwiftUI

/// From macOS 27.3, the permission's instructions in a small panel beside System Settings while an
/// ask is out and it is in front, the one the person is at open with a close-up.
@MainActor
final class PermissionPanel: NSWindowController, NSWindowDelegate {
    private let permission: Permission
    private let content = NSHostingView(rootView: PanelContent(open: .add))
    private var following: Task<Void, Never>?

    /// Shows itself while an ask is out.
    init(permission: Permission) {
        self.permission = permission
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
            backing: .buffered,
            defer: false)
        panel.isFloatingPanel = true
        // A panel hides whenever its app is not in front, and while this one shows it never is.
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentView = content
        panel.title = Permission.title
        super.init(window: panel)
        panel.delegate = self

        onEveryChange(self) { panel in
            let permission = panel.permission
            if permission.isWaiting, !permission.isAllowed { panel.show() } else { panel.hide() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("built in code, never from a nib") }

    /// Closed by the person: the ask is set aside, and the next one shows the panel again.
    func windowWillClose(_ notification: Notification) {
        hide()
        permission.stopWaiting()
    }

    /// Places the panel beside System Settings once its window has come and stopped moving, then
    /// keeps it there and on the instruction the person is at. Showing it again while it shows
    /// changes nothing.
    private func show() {
        guard following == nil, let panel = window else { return }
        following = Task { [weak self] in
            guard let self else { return }
            var follower = SystemSettingsFollower(startedAt: .now)
            var tracker = PermissionInstruction.Tracker(
                answer: permission.answer,
                sheet: SystemSettings.windowInFront.flatMap { SystemSettingsSheet(among: $0.windows) }
            )
            open(tracker.instruction)
            // Left by a return once cancelled: what cancels it has already put the panel away, and
            // a show since may have started the next.
            while true {
                try? await Task.sleep(for: Self.lookEvery)
                guard !Task.isCancelled else { return }
                guard let settings = SystemSettings.windowInFront else {
                    guard follower.waits(isRunning: SystemSettings.isRunning, at: .now) else { break }
                    panel.orderOut(nil)
                    continue
                }
                let sheet = SystemSettingsSheet(among: settings.windows)
                if tracker.needsRead(answer: permission.answer, sheet: sheet) {
                    await permission.readAgain()
                    guard !Task.isCancelled else { return }
                }
                if tracker.see(answer: permission.answer, sheet: sheet) {
                    // Not moved on this look too: the panel's new height is not applied yet.
                    open(tracker.instruction)
                } else if let rest = follower.rest(settings.frame) {
                    stand(panel, beside: rest.frame, isFirst: rest.isFirst)
                }
                if follower.hasStoodBeside, !panel.isVisible { panel.orderFrontRegardless() }
            }
            hide()
            permission.stopWaiting()
        }
    }

    /// How often System Settings' windows are looked at.
    private static let lookEvery = Duration.milliseconds(150)

    /// Beside `settings` where the screen has room; the first time, in a corner where it has
    /// none.
    private func stand(_ panel: NSWindow, beside settings: NSRect, isFirst: Bool) {
        let size = panel.frame.size
        guard
            let topLeft = Self.topLeft(width: size.width, beside: settings)
                ?? (isFirst ? Self.corner(width: size.width) : nil)
        else { return }
        panel.setFrame(
            NSRect(x: topLeft.x, y: topLeft.y - size.height, width: size.width, height: size.height),
            display: true, animate: !isFirst)
    }

    /// Opens `instruction`, and the hosting view resizes the panel to it from the top edge, so the
    /// ones above stay where the eye left them. The size is left to the hosting view alone: a
    /// second resize here would compete with it.
    private func open(_ instruction: PermissionInstruction?) {
        content.rootView = PanelContent(open: instruction)
    }

    /// Ordered out, never closed: a panel closed before it first shows stays blank once shown.
    private func hide() {
        following?.cancel()
        following = nil
        window?.orderOut(nil)
    }

    /// The panel's top-left corner: to the right of System Settings, tops aligned; to its left
    /// where the screen has no room; nil where it has room on neither side. By the top, since the
    /// panel's height follows the instruction it opens.
    private static func topLeft(width: CGFloat, beside settings: NSRect) -> NSPoint? {
        let screen = NSScreen.screens.first { $0.frame.intersects(settings) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return nil }
        var x = settings.maxX + gap
        if x + width > visible.maxX { x = settings.minX - gap - width }
        guard x >= visible.minX else { return nil }
        return NSPoint(x: x, y: min(settings.maxY, visible.maxY))
    }

    private static func corner(width: CGFloat) -> NSPoint {
        let visible = NSScreen.main?.visibleFrame ?? .zero
        return NSPoint(x: visible.maxX - width - gap, y: visible.maxY - gap)
    }

    private static let gap: CGFloat = 16
}

private struct PanelContent: View {
    let open: PermissionInstruction?

    var body: some View {
        PermissionInstructions(open: open)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .frame(width: 340, alignment: .leading)
    }
}
