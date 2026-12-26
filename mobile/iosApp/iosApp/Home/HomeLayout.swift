import SwiftUI

/// How Home uses the space there is, whatever the device.
nonisolated enum HomeArrangement: Equatable {
    /// One narrow column.
    case phone
    /// Wide but low, as on a phone on its side.
    case low
    /// One wide column.
    case tall
    /// The next position beside the categories.
    case wide

    init(_ size: CGSize, hasLargeText: Bool = false) {
        self = if size.width < 600 {
            .phone
        } else if size.height < 500 {
            .low
        } else if size.width > size.height, size.width >= 900, !hasLargeText {
            .wide
        } else {
            .tall
        }
    }

    /// In line with the system's large title.
    var margin: CGFloat { self == .phone || self == .low ? Spacing.large : 20 }

    var categoryColumns: Int { self == .low || self == .tall ? 4 : 2 }

    var puzzleColumns: Int { self == .low || self == .tall ? 10 : 5 }

    /// `nil` when the board is as wide as its card.
    var boardSide: CGFloat? {
        switch self {
        case .phone, .low: 112
        case .tall: 260
        case .wide: nil
        }
    }
}

/// Places the next position, the categories and the puzzles, in that order.
nonisolated struct HomeLayout: Layout {
    let arrangement: HomeArrangement

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        return CGSize(width: width, height: frames(width: width, subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(width: bounds.width, subviews)) {
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func frames(width: CGFloat, _ subviews: Subviews) -> [CGRect] {
        let (next, categories, puzzles) = (subviews[0], subviews[1], subviews[2])
        func height(_ view: LayoutSubview, _ width: CGFloat) -> CGFloat {
            view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }

        guard arrangement == .wide else {
            var y: CGFloat = 0
            return subviews.map { view in
                let frame = CGRect(x: 0, y: y, width: width, height: height(view, width))
                y = frame.maxY
                return frame
            }
        }
        let gap = Spacing.extraLarge
        let side = min(400, (width - gap) * 0.36)
        let rest = width - gap - side
        let nextHeight = height(next, side)
        let left = nextHeight + height(puzzles, side)
        return [
            CGRect(x: 0, y: 0, width: side, height: nextHeight),
            // Ends level with the puzzles.
            CGRect(x: side + gap, y: 0, width: rest, height: max(left, height(categories, rest))),
            CGRect(x: 0, y: nextHeight, width: side, height: left - nextHeight)
        ]
    }
}
