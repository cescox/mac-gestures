import Recognition
import Recordings

/// What a recording's frames hold, counted by the glossary's definitions rather than the
/// recogniser's code: bursts of fingers that landed together, and the fingers down at each press.
///
/// A contact is a finger unless it landed in the palm guard or within finger spacing of the resting
/// spot, was already down when the file began, or is a finger of its own burst landing again.
struct Tally {
    /// Fingers that landed together, and what they made.
    struct Burst: Equatable {
        enum Kind: Equatable {
            case tap
            case swipe(Direction)
            /// A finger strayed past the drift without the hand crossing it, or the hand stayed
            /// down too long.
            case neither
        }

        let fingers: Int
        let kind: Kind
    }

    /// The button going down: the fingers down, and whether a resting contact was alone on the
    /// glass.
    struct ButtonDown: Equatable {
        let fingers: Int
        let restingAlone: Bool
    }

    let bursts: [Burst]
    let buttonDowns: [ButtonDown]

    var taps: [Int: Int] {
        Dictionary(grouping: bursts.filter { $0.kind == .tap }, by: \.fingers).mapValues(\.count)
    }

    func swipes(fingers: Int) -> [Direction: Int] {
        var ways: [Direction: Int] = [:]
        for burst in bursts where burst.fingers == fingers {
            if case let .swipe(direction) = burst.kind { ways[direction, default: 0] += 1 }
        }
        return ways
    }

    var heard: [Int: Int] {
        Dictionary(grouping: buttonDowns.map { $0.restingAlone ? 1 : $0.fingers }, by: { $0 })
            .mapValues(\.count)
    }

    var clicks: Int { buttonDowns.filter { $0.fingers > 0 }.count }

    init(_ recording: String, resting: Position? = nil) throws {
        self.init(try Replay.of(recording), resting: resting)
    }

    /// Those events, tallied; whatever lands within finger spacing of `resting` is that contact.
    init(_ events: [(TrackpadEvent, at: Instant)], resting: Position? = nil) {
        var down: [Key: Landing] = [:]
        var landings: [Landing] = []
        var buttonDowns: [ButtonDown] = []

        for (event, at) in events {
            switch event {
            case let .touches(touches):
                for touch in touches {
                    let key = Key(trackpad: touch.trackpad, identity: touch.identity)
                    let here = touch.size.position(of: touch.point)
                    if !touch.phase.isDisjoint(with: [.ended, .cancelled]) {
                        down.removeValue(forKey: key)?.lift(at: at, at: here)
                    } else if let landing = down[key] {
                        landing.move(to: here, at: at)
                    } else {
                        let kind: Landing.Kind = if Self.guarded.covers(here, on: touch.size) {
                            .guarded
                        } else if let resting, here.distance(to: resting) <= Recogniser.fingerSpacing {
                            .resting
                        } else if !touch.phase.contains(.began) {
                            .alreadyDown
                        } else {
                            .finger
                        }
                        let landing = Landing(key: key, landed: at, at: here, kind: kind)
                        down[key] = landing
                        landings.append(landing)
                    }
                }
                // A touch its trackpad's report leaves out has lifted.
                let mentioned = Set(touches.map { Key(trackpad: $0.trackpad, identity: $0.identity) })
                let trackpads = Set(touches.map(\.trackpad))
                for key in down.keys where trackpads.contains(key.trackpad) && !mentioned.contains(key) {
                    down.removeValue(forKey: key)?.lift(at: at, at: nil)
                }
            case .pressed:
                let fingers = down.values.filter { $0.kind == .finger }.count
                let resting = down.values.contains { $0.kind == .resting }
                buttonDowns.append(ButtonDown(fingers: fingers, restingAlone: fingers == 0 && resting))
            case .gap, .disconnected, .stopped:
                // No touch down before any of these is ever reported lifted.
                for landing in down.values { landing.lift(at: at, at: nil) }
                down.removeAll()
            case .released:
                break
            }
        }

        self.bursts = Self.grouped(landings.filter { $0.kind == .finger }).map(Self.burst)
        self.buttonDowns = buttonDowns
    }

    /// Fingers chained into bursts, each landing within the together interval of one already in it.
    /// A finger landing again where one of its burst just lifted is that finger.
    private static func grouped(_ fingers: [Landing]) -> [[Landing]] {
        var bursts: [[Landing]] = []
        for finger in fingers {
            let index = bursts.lastIndex { burst in
                burst[0].key.trackpad == finger.key.trackpad
                    && burst.contains { finger.landed.value - $0.landed.value <= together }
            }
            guard let index else {
                bursts.append([finger])
                continue
            }
            if let earlier = bursts[index].first(where: { $0.isLandingAgain(finger) }) {
                earlier.carryOn(with: finger)
            } else {
                bursts[index].append(finger)
            }
        }
        return bursts
    }

    private static func burst(_ fingers: [Landing]) -> Burst {
        let instants = Set(fingers.flatMap { $0.path.map(\.at.value) }).sorted()
        let lastLift = fingers.compactMap(\.lifted).map(\.value).max()
        for instant in instants where lastLift.map({ instant <= $0 }) ?? true {
            let slide = fingers.map { $0.displacement(at: Instant(instant)) }
            let dx = slide.map(\.dx).reduce(0, +) / Double(fingers.count)
            let dy = slide.map(\.dy).reduce(0, +) / Double(fingers.count)
            if (dx * dx + dy * dy).squareRoot() > drift.value {
                let direction: Direction = abs(dx) >= abs(dy) ? (dx > 0 ? .right : .left) : (dy > 0 ? .up : .down)
                return Burst(fingers: fingers.count, kind: .swipe(direction))
            }
        }
        let stayed = fingers.allSatisfy { !($0.farthest > drift) }
        let landed = fingers.map(\.landed.value).min()!
        let quick = lastLift.map { $0 - landed <= tapWindow } ?? false
        return Burst(fingers: fingers.count, kind: stayed && quick ? .tap : .neither)
    }

    private static let shipped = Thresholds()
    private static let together = shipped.togetherInterval
    private static let tapWindow = shipped.tapWindow
    private static let drift = shipped.drift
    private static let guarded = Thresholds.shippedPalmGuard

    private struct Key: Hashable {
        let trackpad: AnyHashable
        let identity: AnyHashable
    }

    /// One contact from landing to lift. A class, so a finger landing again carries on its path.
    private final class Landing {
        enum Kind { case finger, guarded, resting, alreadyDown }

        let key: Key
        let landed: Instant
        let kind: Kind
        private(set) var path: [(at: Instant, position: Position)]
        private(set) var lifted: Instant?

        init(key: Key, landed: Instant, at position: Position, kind: Kind) {
            self.key = key
            self.landed = landed
            self.kind = kind
            path = [(landed, position)]
        }

        func move(to position: Position, at instant: Instant) {
            path.append((instant, position))
        }

        func lift(at instant: Instant, at position: Position?) {
            if let position { path.append((instant, position)) }
            lifted = instant
        }

        func isLandingAgain(_ other: Landing) -> Bool {
            guard let lifted, lifted <= other.landed else { return false }
            return path.last!.position.distance(to: other.path[0].position) <= Recogniser.fingerSpacing
        }

        func carryOn(with other: Landing) {
            path += other.path
            lifted = other.lifted
        }

        func displacement(at instant: Instant) -> (dx: Double, dy: Double) {
            let now = path.last { $0.at <= instant }?.position ?? path[0].position
            return (now.x - path[0].position.x, now.y - path[0].position.y)
        }

        var farthest: Millimetres {
            Millimetres(path.map { $0.position.distance(to: path[0].position).value }.max() ?? 0)
        }
    }
}
