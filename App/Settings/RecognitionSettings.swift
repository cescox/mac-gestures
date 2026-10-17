import Foundation
import struct Recognition.Millimetres
import struct Recognition.PalmGuard
import struct Recognition.Thresholds

/// What a person set for how touches are judged, remembered values included, and the `Thresholds`
/// that makes in force. The engine never sees a remembered value: `thresholds` leaves out whatever
/// is switched off.
struct RecognitionSettings: Equatable, Sendable {
    /// What the engine ships with.
    private static let shipped = Thresholds()

    /// *Finger timing*: how far apart contacts may land, and lift, and still be one tap.
    var togetherInterval = shipped.togetherInterval
    /// *Tap length*: how long a tap may last, first landing to last lift.
    var tapWindow = shipped.tapWindow
    /// *Finger drift*: how far fingers may move and still count as not having moved.
    var drift = shipped.drift

    /// *Multiple taps*: whether a tap waits for another to make a different gesture.
    var isMultiTapOn = shipped.multiTapInterval != nil
    /// *Tap speed*: how long a gesture waits for a further tap, remembered while Multiple taps is
    /// off.
    var multiTapInterval = shipped.multiTapInterval!

    /// *Ignore palm brushes*: whether a contact along the bottom, left or right edge is kept out of
    /// every tap. Off as shipped: on for everyone, it could take a thumb that lands low.
    var isPalmGuardOn = shipped.palmGuard != nil
    /// *Ignored border*: how far in from those edges the guard reaches, remembered while it is off.
    /// Leans towards catching the brush, since wrongly counting one runs an action.
    var palmGuardWidth = Millimetres(7)

    /// The limits in force: every value set here, less the ones whose switch is off.
    var thresholds: Thresholds {
        var thresholds = Thresholds()
        thresholds.togetherInterval = togetherInterval
        thresholds.tapWindow = tapWindow
        thresholds.drift = drift
        thresholds.multiTapInterval = isMultiTapOn ? multiTapInterval : nil
        thresholds.palmGuard = isPalmGuardOn ? PalmGuard(width: palmGuardWidth) : nil
        return thresholds
    }
}
