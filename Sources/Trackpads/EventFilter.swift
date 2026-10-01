import CoreGraphics
import Foundation
import Recognition

/// Where one scroll-wheel event sits in a scroll or its momentum. macOS's may-begin comes with
/// the first finger to land, its began once the hand is down. `none` is a mouse's wheel.
enum ScrollPhase: Equatable, Sendable {
    case scrollMayBegin, scrollBegan, scrolling, scrollEnded
    case momentumBegan, momentum, momentumEnded
    case none

    init(of event: CGEvent) {
        let momentum = UInt32(event.getIntegerValueField(.scrollWheelEventMomentumPhase))
        let scroll = UInt32(event.getIntegerValueField(.scrollWheelEventScrollPhase))
        switch CGMomentumScrollPhase(rawValue: momentum) {
        case .begin: self = .momentumBegan
        case .continuous: self = .momentum
        case .end: self = .momentumEnded
        default:
            switch CGScrollPhase(rawValue: scroll) {
            case .mayBegin: self = .scrollMayBegin
            case .began: self = .scrollBegan
            case .changed: self = .scrolling
            case .ended, .cancelled: self = .scrollEnded
            default: self = .none
            }
        }
    }
}

/// Where one event of a press sits: the button going down, dragged while held, or coming up. Nil
/// for an event that is no part of a press. The button is the left one, at any finger count.
enum PressPhase: Equatable, Sendable {
    case down, dragged, up

    init?(of event: CGEvent) {
        switch event.type {
        case .leftMouseDown: self = .down
        case .leftMouseDragged: self = .dragged
        case .leftMouseUp: self = .up
        default: return nil
        }
    }
}

/// A filtering tap that drops scrolls beginning under a claimed finger count, and presses made
/// while one is down, so a bound swipe or click does one thing. A press names no device, so a
/// mouse's is taken too while those fingers rest. The tap is on only while it can matter: the
/// window server waits on its answer for every scroll and press.
@MainActor
final class EventFilter {
    /// Everything the tap turns on.
    private(set) var verdicts = Verdicts.unwatched() {
        didSet { tap?.isEnabled = verdicts.wantsTheTap }
    }

    /// The tap while running; dropping it stops it.
    private var tap: EventTap?

    var claims: Claims {
        get { verdicts.claims }
        set { verdicts.claims = newValue }
    }

    /// How many fingers the hand on the glass has, as the engine last answered: never every touch,
    /// since a resting thumb is no part of the hand.
    var handFingers: Int {
        get { verdicts.handFingers }
        set { verdicts.handFingers = newValue }
    }

    /// `pressed` is told of every press the tap takes, as it takes it: the sensor never hears of a
    /// press dropped here. `released` is told when that press's button comes up. False means the
    /// tap could not be created, which a missing Accessibility grant causes.
    @discardableResult
    func start(
        pressed: @escaping @MainActor (Press) -> Void,
        released: @escaping @MainActor (Instant) -> Void
    ) -> Bool {
        guard tap == nil else { return true }
        // Unowned: the tap lives inside this object, and its callbacks stop with it.
        tap = EventTap(
            .defaultTap, over: Self.mask,
            reenabled: { [unowned self] in verdicts.tapReenabled() },
            drops: { [unowned self] event in drops(event, pressed: pressed, released: released) }
        )
        tap?.isEnabled = verdicts.wantsTheTap
        return tap != nil
    }

    private static let mask = EventTap.mask(
        of: [CGEventType.scrollWheel, .leftMouseDown, .leftMouseDragged, .leftMouseUp]
    )

    /// Whether the event is dropped, telling `pressed` of a taken press. Not private, for tests.
    func drops(
        _ event: CGEvent,
        pressed: @MainActor (Press) -> Void,
        released: @MainActor (Instant) -> Void
    ) -> Bool {
        if event.type == .scrollWheel {
            return verdicts.drops(ScrollPhase(of: event))
        }
        guard let press = PressPhase(of: event) else { return false }
        guard verdicts.drops(press) else { return false }
        switch press {
        case .down: pressed(Press(event))
        case .dragged: break
        case .up: released(Instant(event))
        }
        return true
    }

    /// Drops the tap, the verdicts and the fingers down; the claims stand.
    func stop() {
        tap = nil
        verdicts = .unwatched(claims: verdicts.claims)
    }
}

extension EventFilter {
    /// The filter's verdicts between events, and from them whether the tap is wanted.
    ///
    /// A scroll's verdict is held to its end: fingers lift one at a time, so its tail would leak.
    /// Momentum keeps its own: the next stroke's may-begin arrives while momentum still runs.
    /// A press's verdict, drags included, is held to its release: fingers lift before the button.
    struct Verdicts {
        /// The scroll under way.
        enum Scroll {
            /// No scroll under way.
            case between
            /// The app is seeing this scroll: unclaimed where it began or the tap rejoined it.
            case shown
            /// Taken from the first event the tap saw: the app sees none of it, the end included.
            case taken
            /// Taken from its began, but the app was shown its may-begin, so it is shown the end.
            case takenExceptTheEnd
            /// Not known: the tap was off, and whatever went past it reached the app.
            case unwatched

            /// Taken in either shape: every event but the end answers this.
            var isTaken: Bool { self == .taken || self == .takenExceptTheEnd }
        }

        var claims: Claims {
            didSet { decideTheTap() }
        }

        /// How many fingers are down, on any trackpad: neither event says which sent it.
        var handFingers = 0 {
            didSet { decideTheTap() }
        }

        /// Whether the tap should be on. Stored, not computed: the change to off is what resets
        /// the scroll verdict.
        private(set) var wantsTheTap = false

        private var pressTaken = false

        private var scroll = Scroll.between
        /// The verdict on the last scroll that moved the page, which momentum takes as it begins.
        private var lastScrollTaken = false
        private var momentumTaken = false

        init(claims: Claims = Claims()) {
            self.claims = claims
            decideTheTap()
        }

        /// The verdicts once the tap has been off: nothing taken, and any scroll under way shown.
        static func unwatched(claims: Claims = Claims()) -> Verdicts {
            var verdicts = Verdicts(claims: claims)
            verdicts.scroll = .unwatched
            return verdicts
        }

        /// Whether any verdict still takes events, which keeps the tap on after the fingers go.
        private var isTaking: Bool {
            scroll.isTaken || momentumTaken || lastScrollTaken || pressTaken
        }

        private var isScrollClaimed: Bool { claims.scrolls.contains(handFingers) }

        /// Never a hand too small to click, whatever is claimed: its press is the mouse button's.
        private var isClickClaimed: Bool {
            Gesture.clickFingerCounts.contains(handFingers) && claims.clicks.contains(handFingers)
        }

        /// After macOS disabled the tap: what went past was never judged, so the verdicts start
        /// over.
        mutating func tapReenabled() {
            scroll = .between
            lastScrollTaken = false
            momentumTaken = false
            pressTaken = false
            decideTheTap()
        }

        private mutating func decideTheTap() {
            let wanted = isScrollClaimed || isClickClaimed || isTaking
            // The scroll alone: a tap no longer wanted has no verdict left taking.
            if wantsTheTap && !wanted { scroll = .unwatched }
            wantsTheTap = wanted
        }

        mutating func drops(_ press: PressPhase) -> Bool {
            defer { decideTheTap() }
            switch press {
            case .down:
                pressTaken = isClickClaimed
                return pressTaken
            case .dragged:
                return pressTaken
            case .up:
                defer { pressTaken = false }
                return pressTaken
            }
        }

        mutating func drops(_ phase: ScrollPhase) -> Bool {
            defer { decideTheTap() }
            switch phase {
            // Not the trackpad's, so never taken, whatever is resting on the glass.
            case .none:
                return false
            case .scrollMayBegin, .scrollBegan:
                // Shown is sticky: an app shown a beginning is owed the end. A began seen first
                // after the tap was off means its may-begin went past.
                let shownABeginning = switch scroll {
                case .shown, .takenExceptTheEnd: true
                case .unwatched: phase == .scrollBegan
                case .between, .taken: false
                }
                scroll = !isScrollClaimed ? .shown : shownABeginning ? .takenExceptTheEnd : .taken
                return scroll.isTaken
            case .scrolling:
                switch scroll {
                // A rejoin: the tap never saw this scroll begin.
                case .between: scroll = isScrollClaimed ? .taken : .shown
                // Under way while the tap was off, so the app's from its beginning.
                case .unwatched: scroll = .shown
                case .shown, .taken, .takenExceptTheEnd: break
                }
                lastScrollTaken = scroll.isTaken
                return lastScrollTaken
            case .scrollEnded:
                defer { scroll = .between }
                return scroll == .taken
            case .momentumBegan:
                momentumTaken = lastScrollTaken
                return momentumTaken
            case .momentum:
                return momentumTaken
            case .momentumEnded:
                defer { momentumTaken = false }
                return momentumTaken
            }
        }
    }
}
