import CoreGraphics
import Foundation
import Recognition

/// Where one event of a press sits, on either button: which button is macOS's verdict, never a
/// finger count. Never add the middle button: the app posts middle clicks itself, and the filter
/// would take its own click.
enum PressPhase: Equatable, Sendable {
    case down, dragged, up

    init?(of event: CGEvent) {
        switch event.type {
        case .leftMouseDown, .rightMouseDown: self = .down
        case .leftMouseDragged, .rightMouseDragged: self = .dragged
        case .leftMouseUp, .rightMouseUp: self = .up
        default: return nil
        }
    }

    static let downsAndUps: [CGEventType] = [
        .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
    ]

    /// Needed only by a tap that takes a press whole.
    static let drags: [CGEventType] = [.leftMouseDragged, .rightMouseDragged]

    /// What the engine is told of `event`, which is of this phase.
    func told(of event: CGEvent) -> TrackpadEvent? {
        switch self {
        case .down: .pressed(Press(event))
        case .dragged: nil
        case .up: .released
        }
    }
}
