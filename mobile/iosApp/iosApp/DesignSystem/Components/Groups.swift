import SwiftUI

/// Above a part of a screen.
struct SectionTitle: View {
    private let title: String
    @Environment(\.palette) private var palette

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .textStyle(.sectionTitle)
            .foregroundStyle(palette.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Rows that belong together, on one card, under a name if they need one.
struct RowGroup<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            if let title { GroupTitle(title) }
            VStack(spacing: 0) { content }
                .background(palette.card, in: .rect(cornerRadius: Radius.group))
        }
        .accessibilityElement(children: .contain)
    }
}

struct GroupTitle: View {
    private let title: String
    @Environment(\.palette) private var palette

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .textStyle(.groupTitle)
            .foregroundStyle(palette.inkSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Between two rows of a group.
struct RowDivider: View {
    @Environment(\.palette) private var palette

    var body: some View {
        palette.inset.frame(height: 1).padding(.horizontal, RowMetrics.margin)
    }
}

enum RowMetrics {
    static let margin: CGFloat = 14
}

/// What a row is called, and a line that explains it.
struct RowText: View {
    let title: String
    var detail: String?
    var isDestructive = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .textStyle(.cardTitle)
                .foregroundStyle(isDestructive ? palette.missed : palette.ink)
            if let detail {
                Text(detail)
                    .textStyle(.note)
                    .foregroundStyle(palette.inkSecondary)
                    .contentTransition(.opacity)
                    .transition(.opening)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A row that leads somewhere.
struct LinkRow: View {
    enum Destination {
        case page
        /// Another app, such as the browser.
        case outside
    }

    var number: RowNumber?
    let title: String
    var detail: String?
    /// A short fact at the end of the row.
    var value: String?
    var destination = Destination.page
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                if let number { number }
                // Very large text needs the width.
                let isStacked = dynamicTypeSize.isAccessibilitySize
                VStack(alignment: .leading, spacing: 1) {
                    RowText(title: title, detail: detail)
                    if let value, isStacked {
                        Text(value).textStyle(.smallLabel).foregroundStyle(palette.inkSecondary)
                    }
                }
                HStack(spacing: 6) {
                    if let value, !isStacked { Text(value).textStyle(.smallLabel) }
                    Image(systemName: destination == .page ? "chevron.right" : "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 20)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(palette.inkSecondary)
                .layoutPriority(1)
            }
            .padding(.leading, RowMetrics.margin)
            .padding(.trailing, Spacing.medium)
            .padding(.vertical, detail == nil ? 6 : Spacing.small)
            .frame(minHeight: detail == nil ? 52 : 60)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(destination == .outside ? .isLink : [])
    }
}

/// Counts a row among others. A check takes the place of the number when the row is done.
struct RowNumber: View {
    let number: Int
    let isDone: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if isDone {
                Image(systemName: "checkmark").font(.system(size: 17, weight: .bold)).transition(.opacity)
            } else {
                Text("\(number)").textStyle(.cardTitle).lineLimit(1).minimumScaleFactor(0.5).transition(.opacity)
            }
        }
        .foregroundStyle(isDone ? palette.onSolved : palette.ink)
        .frame(width: 40, height: 40)
        .background(isDone ? palette.solved : palette.inset, in: .rect(cornerRadius: Radius.tile))
        .animation(Motion.change, value: isDone)
        .accessibilityHidden(true)
    }
}

extension AnyTransition {
    /// For what a row shows only while it is open, or only while it is closed. The rest of the row and the ones below
    /// move past where it is, so it is gone before that, and comes after.
    static var opening: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(Motion.change.delay(0.12)), removal: .opacity.animation(Motion.press)
        )
    }
}
