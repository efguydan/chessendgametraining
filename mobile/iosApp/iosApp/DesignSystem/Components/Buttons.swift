import SwiftUI

/// Dims while pressed. Liquid Glass adds its own response on top.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// A floating button with its name under the icon.
struct ToolButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    @ScaledMetric(relativeTo: .footnote) private var iconSize = 20
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: systemImage)
                    .font(.system(size: iconSize, weight: .semibold))
                    .frame(minHeight: 24)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .textStyle(.toolLabel)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    // Only shrinks for the width.
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .foregroundStyle(palette.ink)
            .opacity(isEnabled ? 1 : 0.4)
            .padding(.horizontal, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: ControlSize.tool)
            .contentShape(.rect(cornerRadius: Radius.button))
            .floatingSurface(.control, in: .rect(cornerRadius: Radius.button))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(title)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
    }
}

/// Below this width a floating button has no room for an icon beside its words, which then take two lines.
private let widthForIcon: CGFloat = 110

/// The main action, floating above the content.
struct MainActionButton: View {
    let title: String
    var systemImage: String?
    var isBusy = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                // Several words shrink a little to stay beside the icon. A single one gives up the icon first.
                OneLine(
                    smallestScale: hasSeveralWords ? Self.smallestScale : 1,
                    minimum: hasSeveralWords ? widthForIcon - 2 * Spacing.small : 0
                ) {
                    iconAndTitle
                    Text(title).lineLimit(1).hidden()
                }
                titleAlone
            }
            .textStyle(.mainAction)
            .foregroundStyle(palette.onAccent)
            .opacity(isEnabled ? 1 : 0.5)
            .padding(.horizontal, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: ControlSize.tool)
            .contentShape(.rect(cornerRadius: Radius.button))
            .floatingSurface(.mainAction, in: .rect(cornerRadius: Radius.button))
        }
        .buttonStyle(PressStyle())
        .animation(Motion.change, value: isBusy)
        .accessibilityShowsLargeContentViewer {
            if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
        }
    }

    /// Of the title, on one line.
    private static let smallestScale: CGFloat = 0.7

    private var hasSeveralWords: Bool { title.contains(" ") }

    private var iconAndTitle: some View {
        HStack(spacing: Spacing.small) {
            if let systemImage {
                ZStack {
                    Image(systemName: systemImage).fontWeight(.semibold).opacity(isBusy ? 0 : 1)
                    if isBusy { ProgressView().tint(palette.onAccent).transition(.opacity) }
                }
            }
            Text(title).lineLimit(1).minimumScaleFactor(Self.smallestScale).contentTransition(.opacity)
        }
    }

    /// Without the icon, and with the space for a second line if there are several words.
    private var titleAlone: some View {
        ZStack {
            Text(title)
                .lineLimit(hasSeveralWords ? 2 : 1)
                .minimumScaleFactor(HoldButton.smallestScale)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
                .opacity(isBusy ? 0 : 1)
            if isBusy { ProgressView().tint(palette.onAccent).transition(.opacity) }
        }
        .padding(.vertical, Spacing.tight)
    }
}

/// A title on one line, with whatever is beside it, and then the title once more to measure it. The ideal width is the
/// least that shows the whole title. `ViewThatFits` therefore takes the next view where it would be cut off.
nonisolated struct OneLine: Layout {
    /// Of the title.
    let smallestScale: CGFloat
    /// The next view also comes where there is less room than this.
    let minimum: CGFloat

    static func leastWidth(line: CGFloat, title: CGFloat, smallestScale: CGFloat) -> CGFloat {
        line - title * (1 - smallestScale)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        var size = subviews[0].sizeThatFits(proposal)
        if proposal.width == nil {
            let title = subviews[1].sizeThatFits(.unspecified).width
            size.width = max(minimum, Self.leastWidth(line: size.width, title: title, smallestScale: smallestScale))
        }
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: proposal)
    }
}

/// A floating button that tells when a finger rests on it, for something that must wait until the player has decided.
struct HoldButton: View {
    let title: String
    let systemImage: String
    /// Gets `true` when a finger comes down, and `false` when it lifts somewhere else or is taken away.
    let onHold: (Bool) -> Void
    /// Runs when the finger lifts on the button. `onHold` is not called then.
    let action: () -> Void

    @State private var size = CGSize.zero
    @State private var isHeld = false
    @State private var isInside = false
    /// Resets by itself when the system takes the touch away.
    @GestureState private var isTouching = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 7) {
            if Self.showsIcon(width: size.width) { Image(systemName: systemImage).imageScale(.small) }
            Text(title)
                .lineLimit(Self.lines(width: size.width, dynamicTypeSize))
                .minimumScaleFactor(Self.smallestScale)
                .multilineTextAlignment(Self.showsIcon(width: size.width) ? .leading : .center)
                .contentTransition(.opacity)
        }
        .textStyle(.action)
        .foregroundStyle(palette.ink)
        .opacity(isTouching && isInside ? 0.6 : 1)
        .animation(Motion.press, value: isTouching && isInside)
        .padding(.horizontal, Spacing.small)
        .frame(maxWidth: .infinity, minHeight: ControlSize.tool)
        .contentShape(.rect(cornerRadius: Radius.button))
        .floatingSurface(.control, in: .rect(cornerRadius: Radius.button))
        .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
        .gesture(press)
        .onChange(of: isTouching) { _, isTouching in
            // The gesture's own end comes first, so a hold that is left was cancelled.
            if !isTouching, isHeld { release() }
        }
        // Something else can take the button's place under the finger, whose touch then ends unnoticed.
        .onDisappear { if isHeld { release() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
    }

    private var press: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { value in
                isInside = CGRect(origin: .zero, size: size).contains(value.location)
                guard !isHeld else { return }
                isHeld = true
                onHold(true)
            }
            .onEnded { value in
                guard CGRect(origin: .zero, size: size).contains(value.location) else { return release() }
                isHeld = false
                action()
            }
    }

    private func release() {
        isHeld = false
        onHold(false)
    }

    /// Of the words, before they are cut off. The main action goes as far where it has given up its icon.
    static let smallestScale: CGFloat = 0.6

    /// Not known yet when the button first appears.
    static func showsIcon(width: CGFloat) -> Bool { width == 0 || width >= widthForIcon }

    /// Two lines where one would have to be too small. Elsewhere one, even if it has to shrink a little.
    static func lines(width: CGFloat, _ dynamicTypeSize: DynamicTypeSize) -> Int {
        width < 135 || dynamicTypeSize >= .xxLarge ? 2 : 1
    }
}

/// The main action inside a card or sheet.
struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { PrimaryLabel(title: title) }
            .buttonStyle(PressStyle())
    }
}

/// The face of a `PrimaryButton`, for a card that can be tapped as a whole.
struct PrimaryLabel: View {
    let title: String
    var textStyle = TextStyle.mainAction
    var minHeight = ControlSize.mainAction
    @Environment(\.palette) private var palette

    var body: some View {
        Text(title)
            .textStyle(textStyle)
            .foregroundStyle(palette.onAccent)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.large)
            .padding(.vertical, Spacing.small)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(palette.accent, in: .rect(cornerRadius: Radius.button))
            .contentShape(.rect)
    }
}

/// Another action inside a card or sheet.
struct SecondaryButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            Text(title)
                .textStyle(.action)
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.tight)
                .padding(.vertical, Spacing.small)
                .frame(maxWidth: .infinity, minHeight: ControlSize.secondaryAction)
                .background(palette.inset, in: .rect(cornerRadius: Radius.button))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
    }
}
