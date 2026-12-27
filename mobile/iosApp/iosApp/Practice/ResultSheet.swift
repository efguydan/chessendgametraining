import SwiftUI

/// Tells the player how the game ended and what they can do next.
struct ResultSheet: View {
    let result: PracticeResult
    let hasNext: Bool
    let onAction: (PracticeAction) -> Void

    @AccessibilityFocusState private var isTitleFocused: Bool
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .scrollBounceBehavior(.basedOnSize)
                // SwiftUI extends a scroll view into any safe area it touches, where its content would leave the sheet.
                .clipShape(.rect(cornerRadius: Radius.sheet))
        }
        .floatingSurface(.sheet, in: .rect(cornerRadius: Radius.sheet))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onAction(.reviewMoves) }
        .onAppear { isTitleFocused = true }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(result.title)
                .textStyle(.resultTitle)
                .foregroundStyle(palette.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Text(result.message)
                .textStyle(.body)
                .foregroundStyle(palette.inkSecondaryOnSheet)
                .padding(.top, Spacing.tight)
            if let comparison = result.comparison {
                bars(comparison).padding(.top, 18)
            }
            if case .nextLesson(let lesson) = result.lessonStep {
                upNext(lesson).padding(.top, 18)
            }
            buttons.padding(.top, 20)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 22)
        .padding([.horizontal, .bottom], 18)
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

    /// Leads on after a success, and otherwise to another try.
    private var main: (title: String, action: PracticeAction) {
        guard result.isSuccess else { return ("Try again", .tryAgain) }
        return switch result.lessonStep {
        case nil: hasNext ? ("Next position", .nextPosition) : ("Random position", .randomPosition)
        case .position(let id): ("Next position", .openLessonPosition(id))
        case .samePosition: ("Try again", .tryAgain)
        case .nextLesson(let lesson): ("Next lesson", .openLesson(lesson.id))
        case .allFinished: ("All lessons", .openLessons)
        }
    }

    private var buttons: some View {
        VStack(spacing: Spacing.small) {
            PrimaryButton(title: main.title) { onAction(main.action) }
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Spacing.small)) : AnyLayout(HStackLayout(spacing: Spacing.small))
            layout {
                SecondaryButton(title: "Review moves") { onAction(.reviewMoves) }
                if result.isSuccess {
                    if result.lessonStep != .samePosition {
                        SecondaryButton(title: "Try again") { onAction(.tryAgain) }
                    }
                } else if hasNext {
                    SecondaryButton(title: "Next position") { onAction(.nextPosition) }
                }
            }
        }
    }
}
