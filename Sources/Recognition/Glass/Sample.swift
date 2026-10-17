/// One touch as the glass reads it, made by `Numbering`. A report names every touch on its
/// trackpad, so one it leaves out has lifted.
struct Sample {
    /// Began, moved and stationary are all down.
    enum Phase {
        case down
        case lifted
    }

    /// The stream's identity, numbered: the only thing that says two contacts were one finger,
    /// when the trackpad ends a touch and begins it again without the finger leaving.
    let touch: Int
    let trackpad: TrackpadNumber
    let position: Position
    let phase: Phase
    /// A touch first heard moved or stationary was already on the glass.
    let began: Bool
    let size: Size
}
