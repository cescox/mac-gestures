import Foundation

/// When a finger last landed on each trackpad, kept after its contacts have settled and gone.
/// Each landing is kept with its contact, so a repeated lift takes back exactly the ones it made.
struct Landings {
    private var byTrackpad: [TrackpadNumber: [(at: Instant, by: Contact.ID)]] = [:]

    func last(on trackpad: TrackpadNumber) -> Instant? {
        byTrackpad[trackpad]?.last?.at
    }

    /// A landing more than a frame old can no longer be a repeated lift, so of those only the
    /// latest is kept.
    mutating func note(_ contact: Contact, at now: Instant) {
        var kept = byTrackpad[contact.trackpad] ?? []
        if let settled = kept.lastIndex(where: { now - $0.at > Glass.frame }) {
            kept.removeFirst(settled)
        }
        kept.append((now, contact.id))
        byTrackpad[contact.trackpad] = kept
    }

    /// Its lift was the stream repeating one.
    mutating func takeBack(madeBy contact: Contact) {
        byTrackpad[contact.trackpad]?.removeAll { $0.by == contact.id }
    }

    mutating func forgetAll() {
        byTrackpad.removeAll()
    }
}
