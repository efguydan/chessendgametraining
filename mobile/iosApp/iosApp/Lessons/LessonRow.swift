import SwiftUI

/// Lessons below each other, for a card.
struct LessonRows: View {
    let lessons: [LessonSummary]
    let onOpen: (LessonSummary.ID) -> Void

    var body: some View {
        ForEach(lessons) { lesson in
            if lesson.id != lessons.first?.id { RowDivider() }
            LessonRow(lesson: lesson) { onOpen(lesson.id) }
        }
    }
}

/// A lesson with its first position, its idea and the player's progress.
struct LessonRow: View {
    let lesson: LessonSummary
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Very large text needs the width.
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
        let heading = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.small))
        Button(action: action) {
            layout {
                StillBoard(content: lesson.board)
                    .clipShape(.rect(cornerRadius: Radius.thumbnail))
                    .frame(width: 64)
                VStack(alignment: .leading, spacing: 2) {
                    heading {
                        Text(lesson.name)
                            .textStyle(.cardTitle)
                            .foregroundStyle(palette.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        progress
                    }
                    Text(lesson.idea)
                        .textStyle(.note)
                        .foregroundStyle(palette.inkSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, Spacing.medium)
            .padding(.trailing, RowMetrics.margin)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(LessonPresentation.spoken(lesson))
    }

    private var progress: some View {
        HStack(spacing: 6) {
            if lesson.solved < lesson.total {
                Text("\(lesson.solved) of \(lesson.total)")
                    .textStyle(.smallLabel)
                    .foregroundStyle(lesson.solved > 0 ? palette.ink : palette.inkSecondary)
                    .contentTransition(.opacity)
                    .transition(.opacity)
            }
            ProgressMark(fraction: lesson.fraction)
        }
        .animation(Motion.progress, value: lesson.solved)
        .layoutPriority(1)
    }
}
