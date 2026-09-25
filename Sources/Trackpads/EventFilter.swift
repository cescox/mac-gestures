import CoreGraphics
import Foundation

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

/// A filtering tap that drops scrolls beginning under a claimed finger count, so a bound swipe does
/// one thing. It is on only while it can matter: the window server waits on its answer for every
/// scroll on the machine. Both counts are told rather than asked for, since nothing arrives to ask
/// on while it is off.
@MainActor
final class EventFilter {
    /// Everything the tap turns on.
    private(set) var verdicts = Verdicts.unwatched(claimed: []) {
        didSet { tap?.isEnabled = verdicts.wantsTheTap }
    }

    /// The tap while running; dropping it stops it.
    private var tap: EventTap?

    /// A change reaches the next scroll, never the one under way.
    var claimed: Set<Int> {
        get { verdicts.claimed }
        set { verdicts.claimed = newValue }
    }

    var touchesDown: Int {
        get { verdicts.touchesDown }
        set { verdicts.touchesDown = newValue }
    }

    /// Creates the tap, filtering until `stop`. False if it could not be: without Accessibility
    /// a filtering tap is refused. True on a filter already running.
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        // Unowned: the tap lives inside this object, and its callbacks stop with it.
        tap = EventTap(
            .defaultTap, over: (1 as CGEventMask) << CGEventMask(CGEventType.scrollWheel.rawValue),
            reenabled: { [unowned self] in verdicts.tapReenabled() },
            drops: { [unowned self] event in verdicts.drops(ScrollPhase(of: event)) }
        )
        tap?.isEnabled = verdicts.wantsTheTap
        return tap != nil
    }

    /// Drops the tap, the verdicts and the fingers down; the claimed counts stand.
    func stop() {
        tap = nil
        verdicts = .unwatched(claimed: verdicts.claimed)
    }
}

extension EventFilter {
    /// The filter's verdicts between events, and from them whether the tap is wanted. A scroll's
    /// verdict is held to its end: fingers lift one at a time, so its tail would leak. Momentum
    /// keeps its own: the next stroke's may-begin arrives while momentum still runs.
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

        var claimed: Set<Int> {
            didSet { decideTheTap() }
        }

        /// How many touches are down, on any trackpad: a scroll event does not say which sent it.
        var touchesDown = 0 {
            didSet { decideTheTap() }
        }

        /// Whether the tap should be on. Stored, not computed: the change to off is what resets
        /// the scroll verdict.
        private(set) var wantsTheTap = false

        private var scroll = Scroll.between
        /// The verdict on the last scroll that moved the page, which momentum takes as it begins.
        private var lastScrollTaken = false
        private var momentumTaken = false

        init(claimed: Set<Int> = []) {
            self.claimed = claimed
            decideTheTap()
        }

        /// The verdicts once the tap has been off: nothing taken, and any scroll under way shown.
        static func unwatched(claimed: Set<Int>) -> Verdicts {
            var verdicts = Verdicts(claimed: claimed)
            verdicts.scroll = .unwatched
            return verdicts
        }

        /// Whether any verdict still takes events, which keeps the tap on after the fingers go.
        private var isTaking: Bool { scroll.isTaken || momentumTaken || lastScrollTaken }

        private var isClaimed: Bool { claimed.contains(touchesDown) }

        /// After macOS disabled the tap: what went past was never judged, so the verdicts start
        /// over.
        mutating func tapReenabled() {
            scroll = .between
            lastScrollTaken = false
            momentumTaken = false
            decideTheTap()
        }

        private mutating func decideTheTap() {
            let wanted = isClaimed || isTaking
            // The scroll alone: a tap no longer wanted has no verdict left taking.
            if wantsTheTap && !wanted { scroll = .unwatched }
            wantsTheTap = wanted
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
                scroll = !isClaimed ? .shown : shownABeginning ? .takenExceptTheEnd : .taken
                return scroll.isTaken
            case .scrolling:
                switch scroll {
                // A rejoin: the tap never saw this scroll begin.
                case .between: scroll = isClaimed ? .taken : .shown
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
