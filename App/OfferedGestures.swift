/// What the product lets someone bind an action to: which finger counts, and how many taps deep.
///
/// The engine decides none of this: a gesture outside the offer finds nothing to run.
enum OfferedGestures {
    /// The finger counts an action can be bound to. One and two are pointing and scrolling, which
    /// belong to the system: leaving them out is what makes recognising them harmless, since a
    /// gesture of one or two finds nothing here to run.
    static let fingerCounts = [3, 4, 5]

    /// The offer alone: the recogniser counts without a ceiling, and a fourth or fifth tap is
    /// judged by the same interval as the third.
    static let tapCounts = 1...5
}
