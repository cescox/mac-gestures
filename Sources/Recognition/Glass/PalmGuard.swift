/// The strip along a trackpad's bottom and side edges where a landing can never be part of a tap.
/// A palm brush arrives and leaves with the fingers, so only where it lands tells it apart.
/// The pad draws it again from the same numbers; the app's tests hold the drawing to `covers`.
public struct PalmGuard: Equatable, Sendable {
    public let width: Millimetres

    /// A share of the height: a side brush lands at the little finger's height. The top edge is
    /// never guarded, since a keyboard meets the trackpad there.
    public static let sideHeight = 0.5

    public init(width: Millimetres) {
        self.width = width
    }

    /// Inclusive at every edge. A trackpad with no dimensions guards nothing, rather than all of
    /// it and never firing.
    public func covers(_ landing: Position, on trackpad: Size) -> Bool {
        guard trackpad.width > 0, trackpad.height > 0 else { return false }
        let width = width.value
        let side = landing.x <= width || trackpad.width - landing.x <= width
        return landing.y <= width || (side && landing.y <= trackpad.height * Self.sideHeight)
    }
}

extension Thresholds {
    /// Judged on its origin, never where it is: a brush that rolls inward stays guarded, and a
    /// finger that slides to the edge stays a finger.
    func landedInTheGuard(_ contact: Contact) -> Bool {
        palmGuard?.covers(contact.origin, on: contact.size) ?? false
    }
}
