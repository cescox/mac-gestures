import SwiftUI

/// A close-up of the part of System Settings where an instruction is followed, the control to press
/// ringed. Drawn, never controls, and never macOS's warnings: only their buttons.
struct SystemSettingsCloseUp: View {
    private let instruction: PermissionInstruction
    @Environment(\.colorScheme) private var colorScheme

    init(of instruction: PermissionInstruction) {
        self.instruction = instruction
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch instruction {
            case .add: plusMenu
            case .override: sheetButtons
            case .confirm: okButtons
            case .remove: selectedApp
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
        .background(.background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.separator) }
        .font(.system(size: 13))
        // A picture: the instruction's sentence says all of it.
        .accessibilityHidden(true)
    }

    private var height: CGFloat {
        switch instruction {
        case .add: 150
        case .override: 112
        case .confirm: 150
        case .remove: 124
        }
    }

    // The list's foot and the menu its + opens, the app offered under Recently Requested.
    private var plusMenu: some View {
        ZStack(alignment: .topLeading) {
            listCard(ringed: .plus) { placeholderRow }
                .frame(width: 230)
                .offset(x: 14, y: -14)
            VStack(alignment: .leading, spacing: 2) {
                Text("Choose App…")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                Divider().padding(.vertical, 3).padding(.horizontal, 8)
                Text("Recently Requested")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 8)
                HStack(spacing: 7) {
                    appIcon(18)
                    Text(Bundle.main.name)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .ringed()
            }
            .padding(6)
            .frame(width: 190, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            // Hung below the +, as macOS hangs it, leaving the ring in sight.
            .offset(x: 26, y: 66)
        }
    }

    // The foot of the sheet, its buttons where macOS puts them: spread as wide as the sheet where
    // there is room, Choose Apps running off a faded edge where there is not.
    private var sheetButtons: some View {
        let buttons = HStack(spacing: 8) {
            button("Override System Protections").ringed()
            Spacer(minLength: 14)
            // Quieter, words and fill together, as every control left unringed is: Choose Apps
            // keeps macOS's blue to be known by, without reading as the one to press. Fainter in
            // dark, where white words keep their contrast on the dimmed blue and would stand out.
            Group {
                button("Cancel")
                button("Choose Apps", isDefault: true)
            }
            .opacity(colorScheme == .dark ? 0.35 : 0.6)
        }
        .padding(.horizontal, 18)
        // Room for the ring, which a fade would otherwise cut.
        .padding(.vertical, 8)
        .frame(minWidth: 420)
        return VStack(spacing: 10) {
            textLine(width: 200)
            textLine(width: 140)
            Divider().padding(.top, 6)
            ViewThatFits(in: .horizontal) {
                buttons
                buttons
                    .fixedSize(horizontal: true, vertical: false)
                    // A zero floor, or the frame takes the buttons' width and the close-up
                    // overflows the panel.
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    .fadingOut(from: 0.85)
            }
        }
        .padding(.top, 16)
        .frame(maxWidth: .infinity)
    }

    // The warnings' OK buttons, their words left out, and Allow under them, which macOS enables
    // once every OK is pressed. Both ringed, since nothing tells when the OKs are done, and red,
    // as macOS draws them.
    private var okButtons: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                textLine(width: nil)
                button("OK", ink: .red).ringed()
            }
            HStack(spacing: 12) {
                textLine(width: nil)
                button("OK", ink: .red)
            }
            Divider()
            let allow = button("Allow System & App Protection Override", ink: .red)
                .ringed()
                .padding(.vertical, 6)
                .padding(.leading, 6)
            // Whole where it fits; where a language makes it longer, its full width faded where the
            // close-up ends, rather than widening the rows.
            ViewThatFits(in: .horizontal) {
                allow
                allow
                    .frame(width: 276, alignment: .leading)
                    .fadingOut(from: 0.85)
            }
            .padding(.leading, -6)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    // The app's row selected in the list, and − under it.
    private var selectedApp: some View {
        listCard(ringed: .minus) {
            placeholderRow
            HStack(spacing: 9) {
                appIcon(22)
                Text(Bundle.main.name)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .padding(.horizontal, 10)
            .background(Color.accentColor)
        }
        .frame(width: 260)
        .offset(x: 14, y: -10)
    }

    private enum Ringed { case plus, minus }

    private var placeholderRow: some View {
        textLine(width: 110)
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
            .padding(.horizontal, 12)
    }

    /// A list as System Settings draws one, with + and − at its foot.
    private func listCard(ringed: Ringed, @ViewBuilder rows: () -> some View) -> some View {
        VStack(spacing: 0) {
            rows()
            Divider()
            HStack(spacing: 10) {
                footButton("+", isRinged: ringed == .plus)
                Divider().frame(height: 16)
                footButton("−", isRinged: ringed == .minus)
                Spacer()
            }
            .padding(.leading, 8)
            .frame(height: 34)
        }
        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func footButton(_ symbol: String, isRinged: Bool) -> some View {
        let label = Text(verbatim: symbol)
            .font(.system(size: 20, weight: .light))
            .frame(width: 26, height: 24)
        if isRinged { label.ringed() } else { label.foregroundStyle(.secondary) }
    }

    private func button(
        _ title: LocalizedStringResource, isDefault: Bool = false, ink: Color? = nil
    ) -> some View {
        Text(title)
            .fixedSize()
            .foregroundStyle(isDefault ? .white : ink ?? .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                isDefault ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.fill.secondary),
                in: RoundedRectangle(cornerRadius: 6))
    }

    /// A line of macOS's text, as a bar: its words are not the point.
    private func textLine(width: CGFloat?) -> some View {
        Capsule().fill(.fill.secondary).frame(width: width, height: 9)
            .frame(maxWidth: width == nil ? .infinity : nil)
    }

    private func appIcon(_ side: CGFloat) -> some View {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: side, height: side)
    }
}

private extension View {
    /// Ringed in the accent colour, still: the eye goes to it without being pulled.
    func ringed() -> some View {
        overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.accentColor, lineWidth: 2.5)
                .padding(-4)
        }
    }

    /// Faded out towards the trailing edge, from `start` of the width: cut off by the close-up's
    /// frame, as a photograph crops.
    func fadingOut(from start: CGFloat) -> some View {
        mask {
            LinearGradient(
                stops: [.init(color: .black, location: start), .init(color: .clear, location: 1)],
                startPoint: .leading, endPoint: .trailing)
        }
    }
}
