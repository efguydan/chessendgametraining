import SwiftUI

/// How Home uses the space there is, whatever the device.
nonisolated enum HomeArrangement: Equatable {
    /// One narrow column.
    case phone
    /// Wide but low, as on a phone on its side.
    case low
    /// One wide column.
    case tall
    /// The next position beside the lessons and the categories.
    case wide
    /// The same with the small cards of a phone, so that they are all in view. An open iPhone Duo on its side.
    case wideAndLow

    init(_ size: CGSize, hasLargeText: Bool = false) {
        self = if size.width < 600 {
            .phone
        } else if size.height < 500 {
            .low
        } else if size.width > size.height, size.width >= 800, size.height < 600, !hasLargeText {
            .wideAndLow
        } else if size.width > size.height, size.width >= 900, !hasLargeText {
            .wide
        } else {
            .tall
        }
    }

    var margin: CGFloat { self == .phone || self == .low ? Spacing.large : 20 }

    var hasTwoSides: Bool { self == .wide || self == .wideAndLow }

    /// For the lessons and the categories.
    var hasSmallCards: Bool { self == .phone || self == .low || self == .wideAndLow }

    var categoryColumns: Int { self == .low || self == .tall ? 4 : 2 }

    var puzzleColumns: Int { self == .low || self == .tall ? 10 : 5 }

    /// `nil` when the board is as wide as its card.
    var boardSide: CGFloat? {
        switch self {
        case .phone, .low: 112
        case .tall: 260
        case .wide, .wideAndLow: nil
        }
    }
}

/// Places the next position, the lessons, the categories and the puzzles, in that order.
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
        let (next, lessons, categories, puzzles) = (subviews[0], subviews[1], subviews[2], subviews[3])
        func height(_ view: LayoutSubview, _ width: CGFloat) -> CGFloat {
            view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }

        guard arrangement.hasTwoSides else {
            var y: CGFloat = 0
            return subviews.enumerated().map { index, view in
                let frame = CGRect(x: 0, y: y, width: width, height: height(view, width))
                // The other parts have a title, which keeps its own distance.
                y = frame.maxY + (index == 0 ? Spacing.small : 0)
                return frame
            }
        }
        let gap = Spacing.extraLarge
        let side = min(400, (width - gap) * 0.36)
        let rest = width - gap - side
        let nextHeight = height(next, side)
        let lessonsHeight = height(lessons, rest)
        // Both sides end level.
        let total = max(nextHeight + height(puzzles, side), lessonsHeight + height(categories, rest))
        return [
            CGRect(x: 0, y: 0, width: side, height: nextHeight),
            CGRect(x: side + gap, y: 0, width: rest, height: lessonsHeight),
            CGRect(x: side + gap, y: lessonsHeight, width: rest, height: total - lessonsHeight),
            CGRect(x: 0, y: nextHeight, width: side, height: total - nextHeight)
        ]
    }
}
