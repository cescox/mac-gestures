import Foundation

/// What `SystemGestureSheet` says: the heading, a lead-in, two steps, why, and a line saying a
/// bound action waits. A value, so a test reads every sentence without a window. Step two offers
/// the option's other choice for the page's finger count and nothing else, so it never offers a
/// choice that would not free the gesture.
extension SystemGestureSheet {
    struct Copy: Equatable {
        let title: String
        let leadIn: String
        /// Bold marks what to look for in the pane: the tab, the setting's name, the choice.
        let steps: [AttributedString]
        let why: String
        let waiting: String?

        init(option: SystemGesture, fingers: Int, partner: SystemGesture?, bound: String?) {
            let offer = Offer(otherChoice: option.otherChoice(freeing: fingers), partner: partner)
            title = Self.title(option)
            leadIn = Self.leadIn(option)
            steps = [Self.open(option), Self.change(option, offer)]
            why = Self.why(option, offer)
            waiting = bound.map(Self.waiting(for:))
        }

        /// What the second step offers: Off, plus the option's other choice where one frees the
        /// gesture. The vertical pair's choices share a finger count, so the step for both carries
        /// no name.
        private enum Offer {
            case off
            case offForBoth
            case otherChoice(String)
            case otherChoiceForBoth

            init(otherChoice: String?, partner: SystemGesture?) {
                switch (otherChoice, partner) {
                case (nil, nil): self = .off
                case (nil, _?): self = .offForBoth
                case let (choice?, nil): self = .otherChoice(choice)
                case (_?, _?): self = .otherChoiceForBoth
                }
            }
        }

        /// Named for the kind of gesture the option takes, never the row's own label: *2 Taps*
        /// would read as macOS acting on a double tap.
        private static func title(_ option: SystemGesture) -> String {
            switch option {
            case .lookUp:
                String(
                    localized: "macOS is using three-finger taps",
                    comment: """
                        Heading of the sheet behind the ⓘ on any tap row of the Three Fingers page \
                        while Look up & data detectors is on Tap with Three Fingers: every count \
                        of tap is macOS's, whichever row opened the sheet.
                        """)
            default:
                String(
                    localized: "macOS is using this swipe",
                    comment: """
                        Heading of the sheet behind the ⓘ on a swipe row a macOS setting has; the \
                        row itself names the direction and the page the finger count.
                        """)
            }
        }

        private static func leadIn(_ option: SystemGesture) -> String {
            switch option {
            case .lookUp:
                String(
                    localized: "To use them in \(Bundle.main.name):",
                    comment: """
                        Opens the steps on the sheet headed "macOS is using three-finger taps"; \
                        "them" is those taps. Ends in a colon; the numbered steps follow. %@ is the app's name.
                        """)
            default:
                String(
                    localized: "To use it in \(Bundle.main.name):",
                    comment: """
                        Opens the steps on the sheet headed "macOS is using this swipe"; "it" is \
                        that swipe. Ends in a colon; the numbered steps follow. %@ is the app's name.
                        """)
            }
        }

        private static func open(_ option: SystemGesture) -> AttributedString {
            AttributedString(
                localized: "Open System Settings › Trackpad › **\(option.heading)**.",
                comment: """
                    The first step on the sheet: where the setting is. The value is the heading of \
                    the Trackpad pane — "Point & Click" or "More Gestures" — as System Settings \
                    spells it; the separators are yours. \
                    The double asterisks make what is between them bold — what the person has to find \
                    in the pane — and stay in every translation.
                    """)
        }

        /// A partner that is on as well is named beside the option, since the pane moves the two
        /// together.
        private static func change(_ option: SystemGesture, _ offer: Offer) -> AttributedString {
            // A partner is only ever the other of the vertical pair, so the pair is named in the
            // pane's order.
            switch offer {
            case let .otherChoice(choice):
                AttributedString(
                    localized: "Turn off “**\(option.name)**”, or set it to **\(choice)**.",
                    comment: """
                        The second step on the sheet while one setting has the gesture and another \
                        of its choices frees it. The first value is the setting's name and the \
                        second that choice, both as System Settings spells them. \
                        The double asterisks make what is between them bold — what the person has to find \
                        in the pane — and stay in every translation.
                        """)
            case .otherChoiceForBoth:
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
            case .offForBoth:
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
            case .off:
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

        private static func why(_ option: SystemGesture, _ offer: Offer) -> String {
            switch (option, offer) {
            case (.lookUp, _):
                String(
                    localized: "It is set to Tap with Three Fingers, and macOS acts on the first tap however many follow.",
                    comment: """
                        The explanation on the sheet while Look up & data detectors has every \
                        three-finger tap: why a double or triple tap is taken along with the \
                        single one. "Tap with Three Fingers" must match the pop-up in System \
                        Settings › Trackpad › Point & Click in this language: the Trackpad \
                        extension's string GNAME_LOOKUP_T3FAP.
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
                    localized: "They share one choice of fingers, so one moves the other. On four, macOS would take four- and five-finger swipes instead.",
                    comment: """
                        The explanation on the sheet for a three-finger swipe up or down while \
                        both Mission Control and App Exposé are on: that moving one moves the \
                        other, and what four fingers would do to the other pages.
                        """)
            case (_, .otherChoice):
                String(
                    localized: "On four fingers, macOS would take four- and five-finger swipes instead.",
                    comment: """
                        The explanation on the sheet for a three-finger swipe while the setting \
                        that has it — Swipe between full-screen applications, Mission Control, or \
                        App Exposé — is on three fingers: what its four-finger choice would do to \
                        the other pages.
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

        private static func waiting(for bound: String) -> String {
            String(
                localized: "“\(bound)” stays bound to it and runs again once macOS lets it go.",
                comment: """
                    The last line of the sheet while an action is bound to the gesture macOS is \
                    using: that the action is kept and fires again once the setting is off. The \
                    value is the action's name as its row shows it.
                    """)
        }

        private static var missionControl: String { SystemGesture.missionControlWithThreeFingers.name }
        private static var appExpose: String { SystemGesture.appExposeWithThreeFingers.name }
    }
}
