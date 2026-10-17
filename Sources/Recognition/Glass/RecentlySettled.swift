import Foundation

/// The contacts the glass settled a moment ago, by touch, so a touch named again soon after reads
/// as the finger given back or its lift repeated. Keeping one keeps its touch's number.
///
/// A contact carried across a gap is never kept: its touch's number went in the gap.
struct RecentlySettled {
    /// Kept for the longest quiet, for a touch given back exactly where it ended.
    private var outlived: [Int: Contact] = [:]

    /// Kept for a dropout interval, for a lift the stream repeats.
    private var settled: [Int: Contact] = [:]

    /// The numbers the glass must not forget.
    var touches: Set<Int> {
        Set(outlived.keys).union(settled.keys)
    }

    mutating func keep(_ strokes: [Stroke]) {
        for stroke in strokes {
            for contact in stroke.contacts where contact.gap == nil {
                if stroke.outlived { outlived[contact.touch] = contact }
                settled[contact.touch] = contact
            }
        }
    }

    /// Kept up to, and not at, the instant its time runs out.
    mutating func forget(by now: Instant) {
        outlived = outlived.filter { now < $0.value.ended! + Glass.longestQuiet }
        settled = settled.filter { now < $0.value.ended! + Glass.dropoutInterval }
    }

    mutating func forget(notOn trackpads: Set<TrackpadNumber>) {
        outlived = outlived.filter { trackpads.contains($0.value.trackpad) }
        settled = settled.filter { trackpads.contains($0.value.trackpad) }
    }

    mutating func forgetAll() {
        outlived.removeAll()
        settled.removeAll()
    }

    mutating func takeBack(givenBackBy sample: Sample) -> Contact? {
        guard outlived[sample.touch]?.isGivenBack(by: sample) == true else { return nil }
        return outlived.removeValue(forKey: sample.touch)
    }

    /// The shape of a just-settled lift reported again.
    func repeatsALift(_ contact: Contact) -> Bool {
        settled[contact.touch]?.trackpad == contact.trackpad
    }
}
