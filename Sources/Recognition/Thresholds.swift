import Foundation

/// The values that decide what a tap is, every one of them set by a person on Tap Tuning. A number
/// nobody sets is the engine's own, and what the product offers belongs to the catalogue: neither
/// lives here. Replaced as a unit, never a field at a time. An interval is how far apart two events
/// may be and still be one; a cap is the most a property may be.
public struct Thresholds: Sendable, Equatable {
    /// How far apart two contacts may land, and lift, and still be one tap. "Three fingers at once"
    /// is not observable, since the trackpad ends and begins a touch while the finger stays; this
    /// is. Lower splits a tap that belonged together, higher merges taps that did not.
    public var togetherInterval: TimeInterval = 0.080

    /// How long a tap may last, first landing to last lift. Judged only at lift: a contact still
    /// down is left alone however long, since a resting hand is the situation this app exists for.
    /// Past it a contact can never be a tap, which is what lets the engine keep one the trackpad
    /// stopped reporting.
    public var durationCap: TimeInterval = 0.250

    /// How far a contact may stray from where it landed. Above the roll a hand makes as it lands,
    /// and well below a slide. Which way to be wrong is decided: set short it refuses a tap and the
    /// finger is still there to try again; set long it runs an action nobody asked for.
    public var travelCap: Millimetres = 3

    /// Whether a tap may be followed by another to make a different gesture, as *Multiple taps*.
    /// On, every accepted tap waits the multi-tap interval before it fires; off, it fires the
    /// moment the fingers lift and a second tap is another single. It decides what follows a tap,
    /// never what one is.
    public var isMultiTapOn = true

    /// How long a gesture waits for a further tap before it fires, as *Tap speed*. Read only while
    /// `isMultiTapOn`. Low runs the single-tap action twice on a double tap, the wrong action; high
    /// costs latency on every action, since the interval is the latency.
    public var multiTapInterval: TimeInterval = 0.350

    /// Whether a contact that lands along the bottom, left or right edge is kept out of every tap,
    /// as *Ignore palm brushes*. A brush arrives with the fingers, so only where it lands tells it
    /// apart. Off by default: a guard on for everyone would silently take a thumb that lands low on
    /// some hands; a person whose taps count a finger too many finds the switch on the page.
    public var isPalmGuardOn = false

    /// How far in from the bottom, left and right edges the palm guard reaches, as *Ignored
    /// border*. Leans towards catching the brush over sparing the thumb, since that is the side
    /// where being wrong runs an action. Kept while the guard is off.
    public var palmGuardWidth: Millimetres = 7

    /// The guard in force: the width while the switch is on, none while it is off. Read here, so
    /// nothing can apply a guard the switch has turned off.
    public var palmGuard: PalmGuard? {
        isPalmGuardOn ? PalmGuard(width: palmGuardWidth) : nil
    }

    public init() {}
}
