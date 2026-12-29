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
        SegmentLayout(isAlwaysColumn: dynamicTypeSize.isAccessibilitySize) {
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
                .padding(.horizontal, SegmentLayout.margin)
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

/// Choices side by side, in equal widths. Where one name would get much smaller than the others, long names get more of
/// the width than short ones. Where that is not enough, the choices stand below each other.
nonisolated struct SegmentLayout: Layout {
    /// Very large text needs the width.
    let isAlwaysColumn: Bool

    /// On both sides of a name.
    static let margin = Spacing.tight
    private static let spacing = Spacing.tight
    /// What a name has to keep of its size. Less looks like a mistake beside the others.
    private static let smallestScale: CGFloat = 0.85

    /// - Parameter names: How wide each name is at its full size.
    /// - Returns: How wide the choices are side by side, or `nil` when there is no room for that.
    static func widths(_ names: [CGFloat], in width: CGFloat) -> [CGFloat]? {
        let count = CGFloat(names.count)
        /// For the names alone.
        let room = width - (count - 1) * spacing - count * 2 * margin
        if names.allSatisfy({ $0 * smallestScale <= room / count }) {
            return names.map { _ in room / count + 2 * margin }
        }
        let needed = names.reduce(0, +)
        guard needed * smallestScale <= room else { return nil }
        let spare = max(0, room - needed) / count
        return names.map { $0 * min(1, room / needed) + spare + 2 * margin }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(0, +)
        let width = proposal.width ?? ideal + CGFloat(subviews.count - 1) * Self.spacing
        return CGSize(width: width, height: frames(of: subviews, width: width).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(of: subviews, width: bounds.width)) {
            let origin = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
            subview.place(at: origin, proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(of subviews: Subviews, width: CGFloat) -> [CGRect] {
        let names = subviews.map { $0.sizeThatFits(.unspecified).width - 2 * Self.margin }
        let widths = isAlwaysColumn ? nil : Self.widths(names, in: width)
        var next = CGPoint.zero
        return subviews.indices.map { index in
            let width = widths?[index] ?? width
            let height = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            defer { if widths == nil { next.y += height + Self.spacing } else { next.x += width + Self.spacing } }
            return CGRect(origin: next, size: CGSize(width: width, height: height))
        }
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
