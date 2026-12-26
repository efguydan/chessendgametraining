import SwiftUI

/// Two to four short choices side by side, of which one is on.
struct SegmentedChoice<Value: Hashable>: View {
    enum Place {
        /// On the background of the screen.
        case screen
        /// On a card.
        case card
    }

    let name: String
    let options: [(value: Value, title: String)]
    let selection: Value
    var place = Place.screen
    let onSelect: (Value) -> Void

    @Namespace private var namespace
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Very large text needs the width.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.tight)) : AnyLayout(HStackLayout(spacing: Spacing.tight))
        layout {
            ForEach(options, id: \.value) { option in
                segment(option.title, isChosen: option.value == selection) { onSelect(option.value) }
            }
        }
        .padding(Spacing.tight)
        .background(place == .screen ? palette.card : palette.surround, in: .rect(cornerRadius: radius))
        .animation(Motion.change, value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }

    private var radius: CGFloat { place == .screen ? Radius.button : 13 }
    private var itemRadius: CGFloat { place == .screen ? Radius.tile : Radius.move }

    private func segment(_ title: String, isChosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .textStyle(.action)
                .foregroundStyle(isChosen ? palette.ink : palette.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, Spacing.tight)
                .frame(maxWidth: .infinity, minHeight: ControlSize.touch)
                .background {
                    if isChosen {
                        RoundedRectangle(cornerRadius: itemRadius)
                            .fill(palette.inset)
                            .matchedGeometryEffect(id: "chosen", in: namespace)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A picture of something to choose, with its name below and a ring when it is on.
struct PictureChoice<Picture: View>: View {
    let title: String
    let isChosen: Bool
    let action: () -> Void
    @ViewBuilder let picture: Picture

    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                picture
                    .clipShape(.rect(cornerRadius: Self.radius))
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: Self.radius + 3)
                            .strokeBorder(palette.solved, lineWidth: 3)
                            .opacity(isChosen ? 1 : 0)
                    }
                Text(title)
                    .textStyle(.smallLabel)
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .animation(Motion.change, value: isChosen)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private static var radius: CGFloat { 14 }
}

/// A row with a switch at its end. The whole row can be tapped.
struct SwitchRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { RowText(title: title, detail: detail) }
            .toggleStyle(SwitchRowStyle())
    }
}

private struct SwitchRowStyle: ToggleStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: Spacing.medium) {
                configuration.label
                track(isOn: configuration.isOn)
            }
            .padding(.horizontal, RowMetrics.margin)
            .padding(.vertical, 9)
            .frame(minHeight: 66)
            .contentShape(.rect)
        }
        .buttonStyle(SwitchPressStyle())
        .animation(Motion.change, value: configuration.isOn)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch)
        }
    }

    private func track(isOn: Bool) -> some View {
        Capsule()
            .fill(isOn ? palette.solved : palette.switchOff)
            .frame(width: 56, height: 32)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(isOn ? palette.onSolved : palette.switchKnob)
                    .frame(width: 26, height: 26)
                    .padding(3)
            }
    }
}

/// The switch itself answers a touch, so the row does not dim.
private struct SwitchPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}
