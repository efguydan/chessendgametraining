import SwiftUI

/// Says what is happening, or asks whether to finish an easy win, always in the same place.
struct StatusView: View {
    let status: PracticeStatus
    let isAsking: Bool
    /// Centred under a board, or lined up with the goal above it.
    var alignment = HorizontalAlignment.center
    @Binding var remembersAnswer: Bool
    let onRequestReply: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(status.title)
                .textStyle(.status)
                .foregroundStyle(palette.ink)
                .contentTransition(.opacity)
                .accessibilityLabel(status.spokenTitle ?? status.title)
            if let detail = status.detail {
                Text(detail)
                    .textStyle(.detail)
                    .foregroundStyle(palette.inkSecondary)
                    .contentTransition(.opacity)
                    .accessibilityLabel(status.spokenDetail ?? detail)
                    .transition(.opacity)
            }
            if isAsking {
                smallButton("Remember my answer", systemImage: remembersAnswer ? "checkmark.square.fill" : "square") {
                    remembersAnswer.toggle()
                }
                .accessibilityAddTraits(remembersAnswer ? .isSelected : [])
            } else if status.offersReply {
                smallButton("Let the opponent move", systemImage: "arrow.turn.down.right", action: onRequestReply)
            }
        }
        .multilineTextAlignment(alignment == .leading ? .leading : .center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(
            maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center)
        )
        .animation(Motion.change, value: status)
        .animation(Motion.change, value: isAsking)
        .accessibilityElement(children: .contain)
    }

    private static let buttonHeight: CGFloat = 24
    /// Easier to hit than it looks: a touch on the line above counts too. Not one below, where the tools may be close.
    private static let touchAbove = ControlSize.touch - buttonHeight

    private func smallButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .textStyle(.label)
                .foregroundStyle(palette.accent)
                .contentTransition(.symbolEffect(.replace))
                .frame(minHeight: Self.buttonHeight)
                .padding(.top, Self.touchAbove)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .padding(.top, -Self.touchAbove)
        .transition(.opacity)
    }
}
