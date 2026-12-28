import SwiftUI

/// A lesson as a function of its state.
struct LessonContentView: View {
    let state: LessonScreenState
    let onAction: (LessonAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        LessonPage(
            line: state.line, buttonTitle: LessonPresentation.title(of: state.main),
            onStep: { onAction(.step($0)) }, onMain: { onAction(.main) }
        ) {
            if let names = state.otherNames {
                Text(names).textStyle(.detail).foregroundStyle(palette.inkSecondary)
            }
            ForEach(Array(state.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph).textStyle(.body).lineSpacing(4).foregroundStyle(palette.ink)
            }
            MistakeCard(mistake: state.mistake)
            AINote(words: state.aiNote)
            positions
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(state.title)
    }

    private var positions: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Side by side, or below each other when the text is too large for that.
            ViewThatFits(in: .horizontal) {
                HStack {
                    SectionTitle("Positions")
                    Spacer()
                    solved
                }
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("Positions")
                    solved
                }
                .padding(.vertical, Spacing.small)
            }
            .lineLimit(1)
            .frame(minHeight: 54)
            RowGroup {
                ForEach(state.positions) { position in
                    if position.id > 0 { RowDivider() }
                    LinkRow(
                        number: RowNumber(number: position.id + 1, isDone: position.isSolved),
                        title: position.title, detail: position.goal, value: position.isSolved ? "Solved" : nil
                    ) { onAction(.openPosition(position.id)) }
                    .accessibilityLabel(LessonPresentation.spoken(position))
                }
            }
        }
        .animation(Motion.change, value: state.positions)
    }

    private var solved: some View {
        Text(BrowsePresentation.solved(state.solvedCount, of: state.positions.count))
            .textStyle(.detail)
            .foregroundStyle(palette.inkSecondary)
            .contentTransition(.opacity)
    }
}
