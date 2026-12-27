import SwiftUI

/// The list of lessons as a function of its state.
struct LessonListContentView: View {
    let state: LessonListScreenState
    let onOpen: (LessonSummary.ID) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { proxy in
            let columns = dynamicTypeSize.isAccessibilitySize ? 1 : Self.columns(in: proxy.size.width)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(state.groups) { group in
                        if columns == 1 { rows(group) } else { cards(group, columns: columns) }
                    }
                }
                .padding(.horizontal, columns == 1 ? Spacing.large : Spacing.extraLarge)
                .padding(.top, Spacing.medium)
                .padding(.bottom, Spacing.extraLarge)
            }
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle("Lessons")
    }

    /// Each column is about as wide as a phone.
    static func columns(in width: CGFloat) -> Int { max(1, Int(width / 360)) }

    private func rows(_ group: LessonGroupSummary) -> some View {
        RowGroup(title: group.name) {
            ForEach(group.lessons) { lesson in
                if lesson.id != group.lessons.first?.id { RowDivider() }
                LessonRow(lesson: lesson) { onOpen(lesson.id) }
            }
        }
    }

    private func cards(_ group: LessonGroupSummary, columns: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupTitle(group.name)
            TileGrid(columns: columns) {
                ForEach(group.lessons) { lesson in
                    LessonRow(lesson: lesson) { onOpen(lesson.id) }
                        .frame(maxHeight: .infinity)
                        .background(palette.card, in: .rect(cornerRadius: Radius.card))
                }
            }
        }
    }
}

/// A lesson with its first position, its idea and the player's progress.
private struct LessonRow: View {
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
