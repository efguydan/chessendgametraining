import SwiftUI

/// Tells the player that a text was written with AI, and where to report a mistake in it.
struct AINote: View {
    /// Also how far to trust the text, because pages differ in what is checked.
    let words: String
    /// Makes the link at least as high as anything to tap, also with the smallest text.
    static let reachOfLink: CGFloat = 15
    @Environment(\.palette) private var palette

    var body: some View {
        TextBesideIcon(systemImage: "info.circle", color: palette.inkSecondary) {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text(words)
                    .textStyle(.note)
                    .lineSpacing(3)
                    .foregroundStyle(palette.inkSecondary)
                TextLink(LessonPresentation.reportMistake, destination: AppInfo.issues, reach: Self.reachOfLink)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        // In line with the text of a card above it.
        .padding(.horizontal, RowMetrics.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A text with an icon at its start. Below each other, such texts begin at the same place, whatever their icons.
struct TextBesideIcon<Content: View>: View {
    let systemImage: String
    let color: Color
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Very large text needs the width.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.medium))
        layout {
            // Every icon takes the width of the widest one.
            Image(systemName: "exclamationmark.triangle")
                .hidden()
                .overlay { Image(systemName: systemImage) }
                .textStyle(.sectionTitle)
                .fontWeight(.semibold)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            content
        }
    }
}
