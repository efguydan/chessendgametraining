@preconcurrency import EndgameCore
import SwiftUI

/// Three tips to choose from, and then a thank-you.
struct TipsSheet: View {
    let model: TipsViewModel

    @State private var height: CGFloat = 360
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            ZStack {
                if model.step == .thanked { thanks.transition(.opacity) } else { choice.transition(.opacity) }
            }
            .padding(.top, Spacing.extraLarge)
            .padding([.horizontal, .bottom], 18)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .animation(Motion.change, value: model.step)
        .presentationDetents([.height(height)])
        .presentationBackground(palette.sheet)
        .interactiveDismissDisabled(isBuying)
    }

    private var isBuying: Bool {
        if case .buying = model.step { true } else { false }
    }

    private var choice: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(
                "Support the app",
                "Everything in the app is free, and a tip unlocks nothing. It only helps to keep the app going."
            )
            VStack(spacing: Spacing.small) {
                ForEach(model.tips) { tip in
                    TipButton(tip: tip, isBusy: model.step == .buying(tip.size)) {
                        Task { await model.buy(tip.size) }
                    }
                }
            }
            .disabled(isBuying)
            .padding(.top, 18)
            if let note {
                Text(note)
                    .textStyle(.detail)
                    .foregroundStyle(palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.medium)
                    .transition(.opacity)
            }
            SecondaryButton(title: model.step == .pending ? "Done" : "Not now") { dismiss() }
                .disabled(isBuying)
                .padding(.top, Spacing.medium)
        }
    }

    private var note: String? {
        switch model.step {
        case .pending: "Your tip is waiting for approval. Thank you!"
        case .failed: "The tip did not go through. You can try again."
        case .choosing, .buying, .thanked: nil
        }
    }

    private var thanks: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("Thank you", "Your tip helps to keep the app free for everyone.")
            PrimaryButton(title: "Done") { dismiss() }.padding(.top, 20)
        }
    }

    private func heading(_ title: String, _ message: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.tight) {
            Text(title)
                .textStyle(.resultTitle)
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .textStyle(.body)
                .foregroundStyle(palette.inkSecondaryOnSheet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TipButton: View {
    let tip: Tip
    let isBusy: Bool
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Very large text needs the room.
        let isLarge = dynamicTypeSize.isAccessibilitySize
        let layout = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
        Button(action: action) {
            layout {
                if !isLarge {
                    PieceTile(piece: Piece(kind: tip.size.piece, side: .white), size: 44)
                }
                Text(tip.name)
                    .textStyle(.cardTitle)
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(tip.price)
                    .textStyle(.action)
                    .opacity(isBusy ? 0 : 1)
                    .overlay { if isBusy { ProgressView().tint(palette.onAccent) } }
                    .foregroundStyle(palette.onAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, Spacing.small)
                    .background(palette.accent, in: .rect(cornerRadius: Radius.tile))
                    .layoutPriority(1)
            }
            .padding(10)
            .background(palette.inset, in: .rect(cornerRadius: Radius.group))
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(tip.name), \(tip.price)")
    }
}

private extension Tip.Size {
    var piece: PieceKind {
        switch self {
        case .small: .pawn
        case .medium: .knight
        case .large: .queen
        }
    }
}
