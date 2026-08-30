import Logging

extension TrackpadLog {
    /// The registry as a person reads it: one line per trackpad, or the fact that there were none.
    /// An empty registry is said: with a trackpad plainly attached, the sandbox is hiding it.
    func report(_ trackpads: [Trackpad]) {
        guard !trackpads.isEmpty else {
            report(registry: ["no trackpads in the IORegistry — none attached, or the sandbox hides them"])
            return
        }
        report(registry: trackpads.map { trackpad in
            [
                "trackpad \(trackpad.id)",
                trackpad.name ?? "(no product name)",
                trackpad.transport ?? "(no transport)",
                trackpad.serialNumber.map { "serial \($0)" } ?? "(no serial)",
                "surface \(number(trackpad.surfaceWidth))×\(number(trackpad.surfaceHeight))",
                "vendor \(number(trackpad.vendorID)) product \(number(trackpad.productID))",
            ].joined(separator: "  ")
        })
    }

    private func number(_ value: Int?) -> String {
        value.map(String.init) ?? "?"
    }
}
