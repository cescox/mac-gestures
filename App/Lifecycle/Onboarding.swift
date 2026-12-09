import Foundation
import Observation
import struct Recognition.Gesture

/// The window that sets the app up. Decided at launch and only then, and owed until the finish step
/// records it, so quitting halfway shows it again. The views lay this out and decide nothing.
@MainActor
@Observable
final class Onboarding {
    enum Step {
        case welcome
        case permission
        case firstGesture
        case updates
        case finish
    }

    let steps: [Step]
    private(set) var step: Step?
    /// Whether onboarding has never been finished on this Mac.
    let isOwed: Bool
    /// Whether the updates switch is shown, decided at launch like the steps.
    let isUpdateChoiceOwed: Bool
    /// Offered on, and stored only once the person moves on from where it is asked, so closing
    /// early asks again.
    var updatesAutomatically = true

    private let permission: Permission
    private let boundActions: BoundActions
    private let systemOptions: SystemOptions
    private let updates: Updates
    private let defaults: UserDefaults
    private let bringToFront: @MainActor () -> Void

    /// The onboarding this launch owes, or nil. `bringToFront` is handed in so a test can drive
    /// every step without taking the foreground.
    init?(
        permission: Permission,
        isOn: Bool,
        boundActions: BoundActions,
        systemOptions: SystemOptions,
        updates: Updates,
        defaults: UserDefaults,
        bringToFront: @escaping @MainActor () -> Void
    ) {
        let isOwed = Self.isOwed(on: defaults)
        // Never over a tap already chosen, at either finger count: Look up can move the offer. Nor
        // to somebody with middle click set anywhere, the action the step starts on.
        let offersFirstGesture =
            !OfferedGestures.all.contains { boundActions[$0] == .middleClick }
            && Self.offeredTaps.allSatisfy { boundActions[$0] == nil }
        // Somebody who switched the app off is not pulled into a window about a permission nothing
        // uses.
        let asksPermission = !permission.isAllowed && (isOwed || isOn)
        steps = (isOwed ? [.welcome] : [])
            + (asksPermission ? [.permission] : [])
            + (isOwed && offersFirstGesture ? [.firstGesture] : [])
            + (!isOwed && updates.isChoiceOwed ? [.updates] : [])
            + (isOwed ? [.finish] : [])
        guard let first = steps.first else { return nil }
        step = first
        self.isOwed = isOwed
        isUpdateChoiceOwed = updates.isChoiceOwed
        self.permission = permission
        self.boundActions = boundActions
        self.systemOptions = systemOptions
        self.updates = updates
        self.defaults = defaults
        self.bringToFront = bringToFront

        // Only on the permission step: somebody who chose Not Now is not pulled back.
        onEveryChange(self) { onboarding in
            guard onboarding.step == .permission, onboarding.permission.isAllowed else { return }
            onboarding.bringToFront()
            onboarding.next()
        }
    }

    private static func isOwed(on defaults: UserDefaults) -> Bool {
        !defaults.bool(forKey: finishedKey)
    }

    private static let finishedKey = "hasFinishedOnboarding"

    // MARK: - What the steps say

    /// Whether Look up has the three-finger tap, which moves the offer to four fingers. Read live.
    private var isLookUpOnThreeFingers: Bool {
        switch systemOptions.owner(of: Self.threeFingerTap) {
        case .lookUp?: true
        case .threeFingerDrag?, .pagesWithThreeFingers?, .spacesWithThreeFingers?,
            .spacesWithFourFingers?, .missionControlWithThreeFingers?, .appExposeWithThreeFingers?,
            .missionControlWithFourFingers?, .appExposeWithFourFingers?, nil:
            false
        }
    }

    /// The tap the first gesture is on once added; until then the one offered: three, or four
    /// while Look up owns the three-finger tap.
    var offeredFingers: Int {
        (firstGesture ?? offeredTap).fingers
    }

    private var offeredTap: Gesture {
        isLookUpOnThreeFingers ? Self.fourFingerTap : Self.threeFingerTap
    }

    private static let threeFingerTap = Gesture.tap(fingers: 3, count: 1)
    private static let fourFingerTap = Gesture.tap(fingers: 4, count: 1)
    private static let offeredTaps = [threeFingerTap, fourFingerTap]

    /// Whether macOS lets the app see the trackpad, read live.
    var isAllowed: Bool {
        permission.isAllowed
    }

    /// The offered tap given an action here. Any action: the step is offered only while both
    /// taps are free.
    private var firstGesture: Gesture? {
        Self.offeredTaps.first { boundActions[$0] != nil }
    }

    /// Whether the offered tap now has an action, so the step has it to try.
    var isFirstGestureAdded: Bool {
        firstGesture != nil
    }

    /// What the offered tap was given here.
    var addedAction: Action? {
        firstGesture.flatMap { boundActions[$0] }
    }

    /// Whether Back has a step to return to.
    var hasStepBefore: Bool {
        (step.flatMap(steps.firstIndex) ?? 0) > 0
    }

    // MARK: - The buttons

    /// The step after this one, or the end. A permission granted meanwhile is passed over.
    func next() {
        move(by: 1)
    }

    /// The step before this one; the first step stays.
    func back() {
        move(by: -1)
    }

    func askForPermission() {
        permission.ask()
    }

    /// Gives the offered tap `action` and stays, so the step can say what was added: tried there
    /// with the permission, promised for once it comes without.
    func add(_ action: Action) {
        boundActions[offeredTap] = action
    }

    /// Ends onboarding and records it as finished. Answers the finger count whose page opens next.
    func finish() -> Int {
        defaults.set(true, forKey: Self.finishedKey)
        recordUpdateChoice()
        step = nil
        return firstGesture?.fingers ?? OfferedGestures.fingerCounts[0]
    }

    private func move(by offset: Int) {
        guard let current = step.flatMap(steps.firstIndex) else { return }
        var index = current + offset
        while steps.indices.contains(index), steps[index] == .permission, permission.isAllowed {
            index += offset
        }
        // Not Now and Back are a no for now, to an ask from the menu as much as from here.
        if step == .permission { permission.stopWaiting() }
        if step == .updates, offset > 0 { recordUpdateChoice() }
        if index < 0 { return }
        step = steps.indices.contains(index) ? steps[index] : nil
    }

    private func recordUpdateChoice() {
        if isUpdateChoiceOwed { updates.isAutomatic = updatesAutomatically }
    }
}
