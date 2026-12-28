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
        RowGroup(title: group.name) { LessonRows(lessons: group.lessons, onOpen: onOpen) }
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
