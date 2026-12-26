import SwiftUI

/// Tiles in equal columns, with rows as tall as their tallest tile. Rows share any extra height they are offered.
nonisolated struct TileGrid: Layout {
    let columns: Int
    var spacing: CGFloat = Spacing.small

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let natural = rowHeights(subviews, width: width).reduce(0, +) + gaps(subviews)
        return CGSize(width: width, height: max(natural, proposal.height ?? 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var heights = rowHeights(subviews, width: bounds.width)
        let spare = bounds.height - heights.reduce(0, +) - gaps(subviews)
        if spare > 0 { heights = heights.map { $0 + spare / CGFloat(heights.count) } }

        let width = columnWidth(in: bounds.width)
        var y = bounds.minY
        for (row, height) in heights.enumerated() {
            for (column, index) in indices(ofRow: row, count: subviews.count).enumerated() {
                subviews[index].place(
                    at: CGPoint(x: bounds.minX + CGFloat(column) * (width + spacing), y: y),
                    proposal: ProposedViewSize(width: width, height: height)
                )
            }
            y += height + spacing
        }
    }

    private func columnWidth(in width: CGFloat) -> CGFloat {
        max(0, (width - CGFloat(columns - 1) * spacing) / CGFloat(columns))
    }

    private func indices(ofRow row: Int, count: Int) -> Range<Int> {
        row * columns..<min(count, (row + 1) * columns)
    }

    private func rows(_ subviews: Subviews) -> Int { (subviews.count + columns - 1) / columns }

    private func gaps(_ subviews: Subviews) -> CGFloat { CGFloat(max(0, rows(subviews) - 1)) * spacing }

    private func rowHeights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
        let proposal = ProposedViewSize(width: columnWidth(in: width), height: nil)
        return (0..<rows(subviews)).map { row in
            indices(ofRow: row, count: subviews.count).map { subviews[$0].sizeThatFits(proposal).height }.max() ?? 0
        }
    }
}
