import SwiftUI

extension ThresholdGroup {
    /// This group's boxes as a form's sections, one row per entry. Both places draw through here.
    @MainActor @ViewBuilder
    func sections(
        writing settings: Binding<RecognitionSettings>, readings: Column?, hidesIgnoredSliders: Bool
    ) -> some View {
        ForEach(boxes.indices, id: \.self) { index in
            let box = boxes[index]
            if let title = box.title {
                Section {
                    rows(of: box, settings, readings, hidesIgnoredSliders)
                } header: {
                    Text(title)
                }
            } else {
                Section {
                    rows(of: box, settings, readings, hidesIgnoredSliders)
                }
            }
        }
    }

    @MainActor
    private func rows(
        of box: Box, _ settings: Binding<RecognitionSettings>, _ readings: Column?, _ hidesIgnored: Bool
    ) -> some View {
        ForEach(box.entries, id: \.self) { entry in
            switch entry {
            case let .slider(slider):
                SliderRow(
                    slider: slider, settings: settings, readings: readings,
                    hidesWhileIgnored: hidesIgnored)
            case let .switch(setting):
                SwitchRow(setting: setting, settings: settings)
            }
        }
    }
}

private struct SwitchRow: View {
    let setting: ThresholdSwitch
    @Binding var settings: RecognitionSettings

    var body: some View {
        VStack(alignment: .leading) {
            Toggle(setting.title, isOn: isOn)
            Text(setting.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var isOn: Binding<Bool> {
        Binding(
            get: { setting.isOn(in: settings) },
            set: { setting.set($0, in: &settings) }
        )
    }
}

/// Words go under the track and pictures beside it, as System Settings does; neither is handed
/// to the slider itself.
private struct SliderRow: View {
    let slider: ThresholdSlider
    @Binding var settings: RecognitionSettings
    /// Measured over every row so each track ends at one edge; nil draws no reading.
    let readings: Column?
    /// Whether the row goes while its switch is off, rather than greying: hidden where the switch
    /// is on the same page, greyed where it is elsewhere, since rows tied to an unseen control read
    /// as broken.
    let hidesWhileIgnored: Bool

    /// SwiftUI exposes the `HStack` gap nowhere; the padding below reconstructs it.
    private static let besideTheReading: CGFloat = 8

    var body: some View {
        if isInForce || !hidesWhileIgnored {
            row
        }
    }

    private var row: some View {
        // The 2 under the track matches the distance macOS leaves under its own sliders.
        VStack(alignment: .leading) {
            LabeledContent {
                VStack(spacing: 2) {
                    HStack {
                        if case let .symbols(low, _) = slider.ends { symbol(low) }
                        Slider(value: value, in: slider.scale.range, step: slider.scale.step)
                        if case let .symbols(_, high) = slider.ends { symbol(high) }
                        if let readings {
                            Text(slider.reading(slider.displayed(in: settings)))
                                .foregroundStyle(secondaryStyle)
                                .font(readings.drawn)
                                .frame(width: readings.width, alignment: .trailing)
                        }
                    }
                    if case let .names(low, high) = slider.ends {
                        HStack {
                            Text(low)
                            Spacer()
                            Text(high)
                        }
                        .font(.caption)
                        .foregroundStyle(secondaryStyle)
                        // Under the track alone, so the names land at its ends, not the reading
                        // column's.
                        .padding(.trailing, readings.map { $0.width + Self.besideTheReading } ?? 0)
                    }
                }
            } label: {
                Text(slider.title)
                    .foregroundStyle(titleStyle)
            }
            Text(slider.caption(in: settings))
                .font(.caption)
                .foregroundStyle(secondaryStyle)
        }
        .disabled(!isInForce)
    }

    /// Beside the track, never as `minimumValueLabel`/`maximumValueLabel`: those would each take a
    /// focus ring and a Tab stop. Hidden from assistive technology, since it is only a legend.
    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .foregroundStyle(secondaryStyle)
            .accessibilityHidden(true)
    }

    private var isInForce: Bool { slider.isInForce(in: settings) }

    /// `disabled` alone greys the knob and leaves every `Text` at full strength.
    private var titleStyle: HierarchicalShapeStyle { isInForce ? .primary : .tertiary }
    private var secondaryStyle: HierarchicalShapeStyle { isInForce ? .secondary : .tertiary }

    private var value: Binding<Double> {
        let (slider, settings) = (slider, $settings)
        return Binding(
            get: { slider.scale.position(for: slider.displayed(in: settings.wrappedValue)) },
            set: { slider.set(slider.scale.position(for: $0), in: &settings.wrappedValue) })
    }
}
