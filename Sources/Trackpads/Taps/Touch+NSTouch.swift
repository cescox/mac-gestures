import AppKit
import Recognition

extension Touch {
    /// The touch AppKit reported, or nil for one with no identity to follow it by.
    init?(_ touch: NSTouch, on trackpad: AnyHashable) {
        guard let identity = touch.identity as? NSObject else { return nil }
        self.init(
            identity: identity,
            trackpad: trackpad,
            point: Point(
                x: Double(touch.normalizedPosition.x), y: Double(touch.normalizedPosition.y)
            ),
            phase: Phase(touch.phase),
            size: Size(points: touch.deviceSize)
        )
    }
}

extension Touch.Phase {
    /// The stream's phase, flag by flag rather than by raw value, which AppKit may renumber.
    init(_ phase: NSTouch.Phase) {
        let pairs: [(NSTouch.Phase, Touch.Phase)] = [
            (.began, .began), (.moved, .moved), (.stationary, .stationary),
            (.ended, .ended), (.cancelled, .cancelled),
        ]
        self = pairs.reduce(into: []) { result, pair in
            if phase.contains(pair.0) { result.insert(pair.1) }
        }
    }
}

extension Size {
    /// A trackpad's size from `NSTouch.deviceSize`, in points at 72 to the inch.
    init(points: CGSize) {
        self.init(
            millimetresWide: Double(points.width) * 25.4 / 72,
            high: Double(points.height) * 25.4 / 72
        )
    }
}
