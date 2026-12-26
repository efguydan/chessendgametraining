import SwiftUI

/// The numbered positions of a subcategory.
struct PositionGrid: View {
    let cells: [PositionCell]
    /// The width that a cell has at least, at the standard text size.
    var cellSize: CGFloat = 46
    let onOpen: (PositionCell.ID) -> Void

    @ScaledMetric(relativeTo: .footnote) private var textScale = 1.0

    var body: some View {
        let scale = max(1, textScale)
        // Every cell has the same height, so the grid knows its length without making the cells out of sight.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cellSize * scale), spacing: 7)], spacing: 7) {
            ForEach(cells) { cell in
                PositionButton(cell: cell, height: max(50, cellSize) * scale) { onOpen(cell.id) }
            }
        }
    }
}

private struct PositionButton: View {
    let cell: PositionCell
    let height: CGFloat
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text("\(cell.id.index + 1)").textStyle(.cardTitle)
                if let note = BrowsePresentation.note(for: cell.result) {
                    Text(note).textStyle(.toolLabel).padding(.top, -1)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(ink)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(fill, in: .rect(cornerRadius: Radius.tile))
            .overlay { RoundedRectangle(cornerRadius: Radius.tile).strokeBorder(edge, lineWidth: 2) }
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .animation(Motion.change, value: cell)
        .accessibilityLabel(BrowsePresentation.spoken(cell))
    }

    private var ink: Color {
        switch cell.result {
        case .untouched: palette.ink
        case .missed: palette.missed
        case .solved: palette.onSolved
        }
    }

    private var fill: Color {
        switch cell.result {
        case .untouched: palette.inset
        case .missed: .clear
        case .solved: palette.solved
        }
    }

    private var edge: Color {
        if cell.isLastOpened { return palette.ink }
        return cell.result == .missed ? palette.missedOutline : .clear
    }
}
