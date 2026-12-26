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

/// The main action, floating above the content.
struct MainActionButton: View {
    let title: String
    let systemImage: String
    var isBusy = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.small) {
                ZStack {
                    Image(systemName: systemImage).fontWeight(.semibold).opacity(isBusy ? 0 : 1)
                    if isBusy { ProgressView().tint(palette.onAccent).transition(.opacity) }
                }
                Text(title).lineLimit(1).minimumScaleFactor(0.7)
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
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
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
                .padding(Spacing.small)
                .frame(maxWidth: .infinity, minHeight: ControlSize.secondaryAction)
                .background(palette.inset, in: .rect(cornerRadius: Radius.button))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
    }
}
