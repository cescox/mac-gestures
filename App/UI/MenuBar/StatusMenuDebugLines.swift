import AppKit
import Recordings
import Trackpads

extension StatusMenu {
    /// Everything in this menu that is scaffolding, under one heading that says so. Debug builds
    /// only, so nothing here is localised. The mark is offered only while a recording is running;
    /// otherwise it would be a button that quietly did nothing.
    func debugLines(of debugTools: DebugTools?, state: Listening.State) -> [NSMenuItem] {
        guard let debugTools else { return [] }

        // Unlocalised: debug builds only.
        var items: [NSMenuItem] = [.separator(), .sectionHeader(title: "Debug")]
        // The registry read fresh every opening: an unplugged or closed trackpad leaves it.
        let lines = debugTools.summary.lines(state: state, attached: Trackpad.all())
        items.append(NSMenuItem(title: lines.state, action: nil, keyEquivalent: ""))
        if let lastGesture = lines.lastGesture {
            items.append(NSMenuItem(title: lastGesture, action: nil, keyEquivalent: ""))
        }
        items.append(.separator())
        for trackpad in lines.trackpads {
            items.append(NSMenuItem(title: trackpad, action: nil, keyEquivalent: ""))
        }
        if let recording = debugTools.recording, recording.isOn {
            // The key in the title is the global one `Assembly` installs, not a key equivalent of
            // this item, which would work only while the menu is open.
            let mark = NSMenuItem(
                title: "Mark This in the Recording  (or tap ⌃⇧)", action: #selector(self.mark(_:)),
                keyEquivalent: "")
            mark.target = self
            mark.representedObject = recording
            items.append(mark)
        }
        return items
    }

    @objc private func mark(_ item: NSMenuItem) {
        (item.representedObject as? Recording)?.mark()
    }
}
