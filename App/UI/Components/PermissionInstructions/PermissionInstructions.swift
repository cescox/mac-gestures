import SwiftUI

/// From macOS 27.3, the instructions for allowing the app in System Settings, numbered: onboarding
/// lists them, the permission panel opens the one the person is at, with a close-up of where to
/// take it, and ticks those behind it.
struct PermissionInstructions: View {
    /// The one the person is at, open with its close-up and those before it ticked; nil while not
    /// known, every one listed and none open. Removing is listed only while it is the one open.
    var open: PermissionInstruction?
    /// Fewer where there is no room for all: onboarding leaves the warnings to the panel, which
    /// shows them when they come.
    var listed = PermissionInstruction.numbered

    var body: some View {
        // Closer together as a list, apart around an open instruction's close-up.
        VStack(alignment: .leading, spacing: open == nil ? 7 : 12) {
            if open == .remove {
                row(.remove)
                Divider()
            }
            ForEach(listed, id: \.self) { row($0) }
        }
    }

    private func row(_ instruction: PermissionInstruction) -> some View {
        let isOpen = open == instruction
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                marker(instruction)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                line(instruction)
                    .font(.system(size: isOpen ? 15 : 13))
                    // Read as the way while none is open; set back behind the one that is.
                    .foregroundStyle(open == nil || isOpen ? .primary : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isOpen {
                SystemSettingsCloseUp(of: instruction)
                caption(instruction)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func isTicked(_ instruction: PermissionInstruction) -> Bool {
        guard let open, let here = PermissionInstruction.numbered.firstIndex(of: instruction),
            let there = PermissionInstruction.numbered.firstIndex(of: open)
        else { return false }
        return here < there
    }

    private func marker(_ instruction: PermissionInstruction) -> some View {
        let isOpen = open == instruction
        let isTicked = isTicked(instruction)
        return Group {
            if instruction == .remove {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 11, weight: .bold))
            } else if isTicked {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
            } else {
                Text(
                    (PermissionInstruction.numbered.firstIndex(of: instruction) ?? 0) + 1,
                    format: .number)
                    .font(.system(size: 11, weight: .semibold))
            }
        }
        .foregroundStyle(isOpen || isTicked ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
        .frame(width: 20, height: 20)
        .background(
            isTicked ? AnyShapeStyle(Color.green)
                : isOpen ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.fill.secondary),
            in: Circle())
    }

    private func line(_ instruction: PermissionInstruction) -> Text {
        switch instruction {
        case .remove: Text(Self.remove)
        case .add: Self.add
        case .override: Text(Self.override)
        case .confirm: Text(Self.confirm)
        }
    }

    @ViewBuilder
    private func caption(_ instruction: PermissionInstruction) -> some View {
        switch instruction {
        case .remove: Text(Self.removeCaption)
        case .add: EmptyView()
        case .override: Text(Self.overrideCaption)
        case .confirm:
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.warnings)
                Assurance()
            }
        }
    }

    /// With the app's icon beside its name, as the + menu lists it.
    private static var add: Text {
        let icon = NSApp.applicationIconImage.copy() as? NSImage ?? NSImage()
        icon.size = NSSize(width: 15, height: 15)
        return Text(
            "Press **+** under the list, then choose \(Image(nsImage: icon)) \(Bundle.main.name).",
            comment: """
                First of the steps to take in System Settings from macOS 27.3, which lists only \
                apps already allowed: on onboarding's permission step and in the panel kept beside \
                System Settings. "+" is the button under that list; the app is offered under \
                Recently Requested. The first %@ is the app's icon, the second its name.
                """)
    }

    private static let override = AttributedString(
        localized: "Press **Override\u{00A0}System\u{00A0}Protections**, not Choose\u{00A0}Apps.",
        comment: """
            Second of those steps: the buttons of the sheet macOS shows next. Choose Apps, its \
            default, limits the app to apps the person picks and stops its gestures working. Use \
            the words your macOS shows; keep the asterisks and the non-breaking spaces.
            """)

    private static let confirm = AttributedString(
        localized: "Press **OK** on each warning, then **Allow**.",
        comment: """
            Third of the steps to take in System Settings from macOS 27.3, in the panel kept \
            beside it: macOS lists several warnings, each with an OK button, some below the fold, \
            and keeps its Allow button disabled until all are pressed; then it asks for Touch ID \
            or a password. Use the words your macOS shows; keep the asterisks.
            """)

    private static let remove = AttributedString(
        localized: "Select **\(Bundle.main.name)** in the list, then press **−**.",
        comment: """
            On onboarding's permission step and in the panel kept beside System Settings from \
            macOS 27.3, once the person chose Choose Apps: the app is listed as allowed in some \
            apps only, and the only way to every app is to remove it and add it again. "−" is the \
            button under the list. Keep the asterisks. %@ is the app's name.
            """)

    private static let removeCaption = String(
        localized: """
            Choose Apps stops every action from working. Once \(Bundle.main.name) is removed, add \
            it again as below.
            """,
        comment: """
            Under the step to remove the app, in the panel kept beside System Settings: the app \
            asks macOS again by itself once removed, so the steps below can be taken at once. %@ \
            is the app's name.
            """)

    private static let overrideCaption = String(
        localized: "Choose Apps would stop every action from working.",
        comment: """
            Under the step to press Override System Protections, in the panel kept beside System \
            Settings from macOS 27.3. Choose Apps is macOS's default button on that sheet.
            """)

    private static let warnings = String(
        localized: "macOS shows these warnings for every gesture app, \(Bundle.main.name) included.",
        comment: """
            Under the step about macOS's warnings, in the panel kept beside System Settings from \
            macOS 27.3, above the app's promise, which begins "It": the warnings describe what any \
            gesture app could do. %@ is the app's name.
            """)
}
