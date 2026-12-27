import SwiftUI

/// What the sheet and the panel have in common.
struct ResultContent: View {
    let result: PracticeResult
    let hasNext: Bool
    /// One line of text in place of the bars and of the picture of the next lesson.
    let isBrief: Bool
    let isTitleFocused: AccessibilityFocusState<Bool>.Binding
    let onAction: (PracticeAction) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// How small a long title gets to stay on one line.
    static let smallestTitle: CGFloat = 0.75

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(result.title)
                .textStyle(.resultTitle)
                .foregroundStyle(palette.ink)
                // A second line would cover the board. Larger text takes it all the same.
                .lineLimit(isBrief && dynamicTypeSize <= .large ? 1 : nil)
                .minimumScaleFactor(isBrief ? Self.smallestTitle : 1)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused(isTitleFocused)
            Text(isBrief ? result.brief ?? result.message : result.message)
                .textStyle(.body)
                .foregroundStyle(palette.inkSecondaryOnSheet)
                .padding(.top, Spacing.tight)
            if !isBrief {
                if let comparison = result.comparison {
                    bars(comparison).padding(.top, 18)
                }
                if case .nextLesson(let lesson) = result.lessonStep {
                    upNext(lesson).padding(.top, 18)
                }
            }
            buttons.padding(.top, isBrief ? Spacing.large : 20)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 22)
        .padding(.horizontal, 18)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onAction(.closeResult) }
    }

    private func bars(_ comparison: PracticeResult.Comparison) -> some View {
        let longest = Double(max(comparison.moves, comparison.fastest, 1))
        return Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
            bar("You", comparison.moves, longest: longest, color: palette.solved, ink: palette.ink)
            bar(
                "Fastest", comparison.fastest, longest: longest,
                color: palette.comparison, ink: palette.inkSecondaryOnSheet
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "You took \(PracticePresentation.moves(comparison.moves)). "
                + "The fastest win takes \(PracticePresentation.moves(comparison.fastest))"
        )
    }

    private func bar(_ name: String, _ moves: Int, longest: Double, color: Color, ink: Color) -> some View {
        GridRow {
            Text(name).frame(minWidth: 74, alignment: .leading)
            // Very large text needs the room.
            if !dynamicTypeSize.isAccessibilitySize {
                ComparisonBar(fraction: Double(moves) / longest, color: color)
            }
            Text(PracticePresentation.moves(moves)).gridColumnAlignment(.trailing)
        }
        .textStyle(.label)
        .foregroundStyle(ink)
    }

    private func upNext(_ lesson: NextLesson) -> some View {
        HStack(spacing: Spacing.medium) {
            StillBoard(content: lesson.board)
                .clipShape(.rect(cornerRadius: Radius.thumbnail))
                .frame(width: 56)
            VStack(alignment: .leading, spacing: 1) {
                Text("Up next").textStyle(.detail).foregroundStyle(palette.inkSecondaryOnSheet)
                Text(lesson.name).textStyle(.cardTitle).foregroundStyle(palette.ink)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        VStack(spacing: Spacing.small) {
            let main = result.wayOn(hasNext: hasNext)
            PrimaryButton(title: PracticePresentation.title(of: main)) { onAction(main.action) }
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Spacing.small)) : AnyLayout(HStackLayout(spacing: Spacing.small))
            layout {
                SecondaryButton(title: "Review moves") { onAction(.reviewMoves) }
                if result.isSuccess {
                    if main != .tryAgain {
                        SecondaryButton(title: "Try again") { onAction(.tryAgain) }
                    }
                } else if hasNext {
                    SecondaryButton(title: "Next position") { onAction(.nextPosition) }
                }
            }
        }
    }
}
