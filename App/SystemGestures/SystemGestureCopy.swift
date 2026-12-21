import Foundation
import struct Recognition.Gesture

/// What the app says on the sheet about a gesture macOS has: a step offers only a choice that
/// frees the page's gesture, and Middle Drag's lists every setting taking its fingers. A value, so
/// a test reads every sentence without a window.
struct SystemGestureCopy: Equatable {
    let title: String
    let message: String
    /// Bold on what is found in the pane, and nothing else.
    let steps: [AttributedString]
    let why: String
    let line: String?
    /// Where the first step sends the person, as the sheet's button does.
    let location: SystemSettings.Location

    /// `options` are those to change, in `SystemOptions.options(freeing:)`'s order; never empty.
    init(gesture: Gesture, options: [SystemOption], bound: String?) {
        let changes = Self.changes(options, fingers: gesture.fingers)
        if case .move = gesture.kind {
            title = Self.middleDragTitle(options, fingers: gesture.fingers)
            message = Self.middleDragMessage
            let places = SystemSettings.Location.allCases.filter { place in
                changes.contains { $0.option.location == place }
            }
            location = places[0]
            steps = places.flatMap { place in
                [Self.open(place)] + changes.filter { $0.option.location == place }
                    .map { Self.change($0.option, $0.change) }
            }
            why = Self.middleDragWhy(options)
            line = bound.map { _ in Self.middleDragLine }
        } else {
            let (option, change) = (changes[0].option, changes[0].change)
            title = Self.title(option)
            message = Self.message(option)
            location = option.location
            steps = [Self.open(option.location), Self.change(option, change)]
            why = Self.why(option, change)
            line = bound.map(Self.line(for:))
        }
    }

    /// One change per setting, the vertical pair folded into one.
    private static func changes(
        _ options: [SystemOption], fingers: Int
    ) -> [(option: SystemOption, change: Change)] {
        options.reduce(into: []) { changes, option in
            guard !changes.contains(where: { $0.option.sharesChoice(with: option) }) else { return }
            let partner = options.first { $0.sharesChoice(with: option) }
            changes.append((option, Change(otherChoice: option.otherChoice(freeing: fingers), partner: partner)))
        }
    }

    /// What a step asks for: Off, and the option's other choice where one frees the gesture.
    private enum Change {
        case off
        case offForBoth
        case otherChoice(String)
        case otherChoiceForBoth

        init(otherChoice: String?, partner: SystemOption?) {
            switch (otherChoice, partner) {
            case (nil, nil): self = .off
            case (nil, _?): self = .offForBoth
            case let (choice?, nil): self = .otherChoice(choice)
            case (_?, _?): self = .otherChoiceForBoth
            }
        }
    }

    /// Said for the kind of gesture the option takes, never the row's label: *macOS is using 2
    /// Taps* would name a double tap as if macOS acted on that.
    private static func title(_ option: SystemOption) -> String {
        switch option {
        case .lookUp:
            String(
                localized: "macOS is using three-finger taps",
                comment: """
                    Heading of the sheet behind the ⓘ on any tap row of the Three Fingers page \
                    while Look up & data detectors is on Tap with Three Fingers: every count \
                    of tap is macOS's, whichever row opened the sheet.
                    """)
        case .threeFingerDrag:
            String(
                localized: "macOS is using three-finger clicks and swipes",
                comment: """
                    Heading of the sheet behind the ⓘ on the Click row or any swipe row of the \
                    Three Fingers page while Dragging style is on Three Finger Drag: three \
                    fingers moving drag, so the click and every swipe are macOS's, whichever row \
                    opened the sheet.
                    """)
        // The pinches take only Middle Drag, whose sheet has its own heading.
        case .pagesWithThreeFingers, .spacesWithThreeFingers, .spacesWithFourFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .missionControlWithFourFingers, .appExposeWithFourFingers, .apps, .showDesktop:
            String(
                localized: "macOS is using this swipe",
                comment: """
                    Heading of the sheet behind the ⓘ on a swipe row a macOS setting has; the \
                    row itself names the direction and the page the finger count.
                    """)
        }
    }

    private static func message(_ option: SystemOption) -> String {
        switch option {
        case .lookUp, .threeFingerDrag:
            String(
                localized: "To use them in \(Bundle.main.name):",
                comment: """
                    Opens the steps on the sheets headed "macOS is using three-finger taps" and \
                    "macOS is using three-finger clicks and swipes"; "them" is those taps, or \
                    those clicks and swipes. Ends in a colon; the numbered steps follow. %@ is \
                    the app's name.
                    """)
        case .pagesWithThreeFingers, .spacesWithThreeFingers, .spacesWithFourFingers,
            .missionControlWithThreeFingers, .appExposeWithThreeFingers,
            .missionControlWithFourFingers, .appExposeWithFourFingers, .apps, .showDesktop:
            String(
                localized: "To use it in \(Bundle.main.name):",
                comment: """
                    Opens the steps on the sheet headed "macOS is using this swipe"; "it" is \
                    that swipe. Ends in a colon; the numbered steps follow. %@ is the app's name.
                    """)
        }
    }

    static func open(_ location: SystemSettings.Location) -> AttributedString {
        switch location {
        case .pointAndClick, .moreGestures:
            AttributedString(
                localized: "Open System Settings › Trackpad › **\(location.name)**.",
                comment: """
                    The first step on the sheet: where the setting is. The value is the tab of \
                    the Trackpad pane — "Point & Click" or "More Gestures" — as System Settings \
                    spells it; the separators are yours. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        case .pointerControl:
            AttributedString(
                localized: "Open System Settings › Accessibility › **\(location.name)**, and click **Trackpad Options**.",
                comment: """
                    The first step on the sheet for Three Finger Drag, which is not in the \
                    Trackpad pane: where the setting is. The value is "Pointer Control", the page \
                    of the Accessibility pane it sits under; the separators are yours. "Trackpad \
                    Options" is the button there that opens the sheet holding the setting, which \
                    reads "Trackpad Options…" — written without its ellipsis, which would run into \
                    the full stop — and must match System Settings › Accessibility › Pointer \
                    Control in this language: the Accessibility extension's string \
                    pointerControl.trackpadOptions. The double asterisks make what is between them \
                    bold — what the person has to find in the pane — and stay in every translation.
                    """)
        case .zoom:
            AttributedString(
                localized: "Open System Settings › Accessibility › **\(location.name)**.",
                comment: """
                    The first step on the sheet behind the ⚠︎ on a Middle Drag row: where the \
                    setting is. The value is "Zoom", the page of the Accessibility pane it sits \
                    under; the separators are yours. The double asterisks make what is between \
                    them bold — what the person has to find in the pane — and stay in every \
                    translation.
                    """)
        }
    }

    /// Step two: what to change. Off is always one choice.
    private static func change(_ option: SystemOption, _ change: Change) -> AttributedString {
        switch (option, change) {
        case (.threeFingerDrag, _):
            AttributedString(
                localized: "Turn off “**Use trackpad for dragging**”, or set “**Dragging style**” to anything but “**\(option.name)**”.",
                comment: """
                    The second step on the sheet for Three Finger Drag: turning off dragging \
                    altogether frees the three-finger click and swipes, and so does every other \
                    choice of the Dragging style pop-up. Both names must match the sheet behind \
                    System Settings › Accessibility › Pointer Control › Trackpad Options… in this \
                    language: the Accessibility extension's strings \
                    pointerControl.trackpadOptions.draggingEnabled and \
                    pointerControl.trackpadOptions.draggingStyle. The value is the choice to move \
                    away from. The double asterisks make what is between them bold — what the \
                    person has to find in the pane — and stay in every translation.
                    """)
        case let (_, .otherChoice(choice)):
            AttributedString(
                localized: "Turn off “**\(option.name)**”, or set it to **\(choice)**.",
                comment: """
                    The second step on the sheet while one setting has the gesture and another \
                    of its choices frees it. The first value is the setting's name and the \
                    second that choice, both as System Settings spells them. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        case (_, .otherChoiceForBoth):
            AttributedString(
                localized: "Turn off both “**\(Self.missionControl)**” and “**\(Self.appExpose)**”, or set one of them to four fingers.",
                comment: """
                    The second step on the sheet for a three-finger swipe up or down while \
                    both Mission Control and App Exposé are on: they share one choice of \
                    fingers, so moving one moves the other. The values are the two settings' \
                    names. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        case (_, .offForBoth):
            AttributedString(
                localized: "Turn off both “**\(Self.missionControl)**” and “**\(Self.appExpose)**”.",
                comment: """
                    The second step on the sheet for a four- or five-finger swipe up or \
                    down while both Mission Control and App Exposé are on: they share one \
                    choice of fingers, and Off for both is the one choice that frees it, \
                    since either finger count takes it. The values are the two settings' \
                    names. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        case (_, .off):
            AttributedString(
                localized: "Turn off “**\(option.name)**”.",
                comment: """
                    The second step on the sheet for a four- or five-finger swipe: Off is the one \
                    choice of the setting that frees it, since either finger count takes it. The \
                    value is that setting's name — Swipe between full-screen applications, Mission \
                    Control, or App Exposé. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        }
    }

    private static func why(_ option: SystemOption, _ change: Change) -> String {
        switch (option, change) {
        case (.lookUp, _):
            String(
                localized: "It is set to Tap with Three Fingers, so macOS answers the first tap even when you tap twice or more.",
                comment: """
                    The explanation on the sheet while Look up & data detectors has every \
                    three-finger tap: why a double or triple tap is taken along with the \
                    single one. "Tap with Three Fingers" must match the pop-up in System \
                    Settings › Trackpad › Point & Click in this language: the Trackpad \
                    extension's string GNAME_LOOKUP_T3FAP.
                    """)
        case (.threeFingerDrag, _):
            String(
                localized: "While it is on, moving three fingers drags what is under the pointer, so a click or swipe here would run on every drag.",
                comment: """
                    The explanation on the sheet while Three Finger Drag has the three-finger \
                    click and swipes: why one bound here would run whenever three fingers drag.
                    """)
        case (.pagesWithThreeFingers, _):
            String(
                localized: "It is set to swipe with three fingers.",
                comment: """
                    The explanation on the sheet while Swipe between pages has a three-finger \
                    swipe. Says the count rather than the choice, because its two three-finger \
                    choices cannot be told apart.
                    """)
        case (_, .otherChoiceForBoth):
            String(
                localized: "They share one choice of fingers, so one moves the other. Set to four fingers, macOS takes four- and five-finger swipes instead, and those stop working in \(Bundle.main.name).",
                comment: """
                    The explanation on the sheet for a three-finger swipe up or down while \
                    both Mission Control and App Exposé are on: that moving one moves the \
                    other, and what four fingers would do to the other pages. %@ is the app's name.
                    """)
        case (_, .otherChoice):
            String(
                localized: "Set to four fingers, macOS takes four- and five-finger swipes instead, and those stop working in \(Bundle.main.name).",
                comment: """
                    The explanation on the sheet for a three-finger swipe while the setting \
                    that has it — Swipe between full-screen applications, Mission Control, or \
                    App Exposé — is on three fingers: what its four-finger choice would do to \
                    the other pages. %@ is the app's name.
                    """)
        case (_, .offForBoth):
            String(
                localized: "They share one choice of fingers, and on three or on four they take this swipe.",
                comment: """
                    The explanation on the sheet for a four- or five-finger swipe up or \
                    down while both Mission Control and App Exposé are on: that they move \
                    together, and why neither finger count would free it — each takes its \
                    own count and every count above.
                    """)
        case (_, .off):
            String(
                localized: "Whether set to three fingers or four, it takes this swipe.",
                comment: """
                    The explanation on the sheet for a four- or five-finger swipe: why neither finger \
                    count of the setting that has it — Swipe between full-screen applications, Mission \
                    Control, or App Exposé — would free it, since each takes its own count and every \
                    count above.
                    """)
        }
    }

    private static func line(for bound: String) -> String {
        String(
            localized: "“\(bound)” stays set and works again once macOS no longer uses this swipe.",
            comment: """
                The last line of the sheet while an action is bound to the gesture macOS is \
                using: that the action is kept and fires again once the setting is off. The \
                value is the action's name as its row shows it.
                """)
    }

    // MARK: - Middle Drag

    /// Said for what the settings do with the fingers, in the pane's word where one covers them:
    /// Apps is a pinch there and Show Desktop a spread, so those name no gesture.
    private static func middleDragTitle(_ options: [SystemOption], fingers: Int) -> String {
        switch (takenAs(options), fingers) {
        case (.pinches, _), (.swipesAndPinches, _):
            String(
                localized: "macOS is using five fingers",
                comment: """
                    Heading of the sheet behind the ⓘ on the Middle Drag row of the Five Fingers \
                    page while Apps or Show Desktop is on, alone or with a swipe setting: five \
                    fingers dragging can read to macOS as the pinch or the spread they answer.
                    """)
        case (.swipes, _) where options.contains(.threeFingerDrag):
            String(
                localized: "macOS is using three-finger drags",
                comment: """
                    Heading of the sheet behind the ⓘ on the Middle Drag row of the Three Fingers \
                    page while Three Finger Drag is on: three fingers moving drag what is under the \
                    pointer, so Middle Drag cannot have them.
                    """)
        case (.swipes, 3):
            String(
                localized: "macOS is using three-finger swipes",
                comment: """
                    Heading of the sheet behind the ⓘ on the Middle Drag row of the Three Fingers \
                    page while a macOS swipe setting takes three fingers: a drag goes every way, \
                    so one such swipe is enough to take it.
                    """)
        case (.swipes, 4):
            String(
                localized: "macOS is using four-finger swipes",
                comment: """
                    Heading of the sheet behind the ⓘ on the Middle Drag row of the Four Fingers \
                    page while a macOS swipe setting takes four fingers.
                    """)
        case (.swipes, _):
            String(
                localized: "macOS is using five-finger swipes",
                comment: """
                    Heading of the sheet behind the ⓘ on the Middle Drag row of the Five Fingers \
                    page while a macOS swipe setting takes five fingers.
                    """)
        }
    }

    private static var middleDragMessage: String {
        String(
            localized: "To use Middle Drag in \(Bundle.main.name):",
            comment: """
                Opens the steps on the sheet behind the Middle Drag row while macOS is using its \
                fingers. Ends in a colon; the numbered steps follow, one per setting to change. %@ \
                is the app's name.
                """)
    }

    private static func middleDragWhy(_ options: [SystemOption]) -> String {
        switch takenAs(options) {
        case .swipes:
            String(
                localized: "A drag goes in every direction, so it needs every swipe with these fingers.",
                comment: """
                    The explanation on the sheet behind the Middle Drag row while macOS is using its \
                    fingers: why one swipe setting is enough to take it, and why every setting listed \
                    has to change.
                    """)
        case .pinches:
            String(
                localized: "Five fingers dragging can look like a pinch or a spread, so macOS takes some drags for one.",
                comment: """
                    The explanation on the sheet behind the Five Fingers page's Middle Drag row \
                    while Apps or Show Desktop is on: why a pinch or spread setting takes a drag.
                    """)
        case .swipesAndPinches:
            String(
                localized: "A drag goes in every direction, so it needs every swipe with these fingers, and macOS can take it for a pinch or a spread.",
                comment: """
                    The explanation on the sheet behind the Five Fingers page's Middle Drag row \
                    while both a swipe setting and Apps or Show Desktop take five fingers: why \
                    each of them takes a drag.
                    """)
        }
    }

    /// What the settings listed make of fingers moving, for the words that say so.
    private enum TakenAs { case swipes, pinches, swipesAndPinches }

    private static func takenAs(_ options: [SystemOption]) -> TakenAs {
        let isPinch: (SystemOption) -> Bool = { $0 == .apps || $0 == .showDesktop }
        guard options.contains(where: isPinch) else { return .swipes }
        return options.allSatisfy(isPinch) ? .pinches : .swipesAndPinches
    }

    private static var middleDragLine: String {
        String(
            localized: "Middle Drag stays on and works again once macOS no longer uses these fingers.",
            comment: """
                The last line of the sheet behind the Middle Drag row while it was turned on before \
                macOS took its fingers: that it is kept and works again once the settings change.
                """)
    }

    private static var missionControl: String { SystemOption.missionControlWithThreeFingers.name }
    private static var appExpose: String { SystemOption.appExposeWithThreeFingers.name }
}

private extension SystemSettings.Location {
    /// Its name as System Settings spells it.
    var name: String {
        switch self {
        case .pointAndClick:
            String(
                localized: "Point & Click",
                comment: """
                    The tab of the Trackpad pane that Look up & data detectors sits on, named \
                    in the sheet behind a gesture page's note, on the path to the setting. \
                    Must match System Settings › Trackpad in this language: the Trackpad \
                    extension's string Point & Click.
                    """)
        case .moreGestures:
            String(
                localized: "More Gestures",
                comment: """
                    The tab of the Trackpad pane that the swipe options sit on, named in the \
                    sheet behind a gesture page's note, on the path to the setting. Must \
                    match System Settings › Trackpad in this language: the Trackpad \
                    extension's string More Gestures.
                    """)
        case .pointerControl:
            String(
                localized: "Pointer Control",
                comment: """
                    The page of the Accessibility pane that Three Finger Drag sits under, \
                    named in the sheet behind the Three Fingers page's Click and swipe rows, \
                    on the path to the setting. Must match System Settings › Accessibility in \
                    this language: the Accessibility extension's search term \
                    AX_FEATURE_POINTERCONTROL.
                    """)
        case .zoom:
            String(
                localized: "Zoom",
                comment: """
                    The page of the Accessibility pane that the scroll gesture to zoom sits \
                    under, named in the sheet behind the ⚠︎ on a Middle Drag row, on the path to \
                    the setting. Must match System Settings › Accessibility in this language: the \
                    Accessibility extension's search term AX_FEATURE_ZOOM.
                    """)
        }
    }
}
