import SwiftUI

/// Where the parts of the practice screen go, decided by the space there is and not by the device.
nonisolated enum PracticeArrangement: Equatable {
    /// One column, with the board from edge to edge.
    case phone
    /// A large board above, with the controls in two columns below it.
    case tall
    /// The board on one side and the controls on the other.
    case wide

    init(_ size: CGSize) {
        self = if size.width > size.height { .wide } else if size.width >= 600 { .tall } else { .phone }
    }
}

/// Places the goal, board, move strip, status and tools, in that order.
///
/// One layout covers every arrangement, so the views keep their identity and move smoothly when the device turns.
/// It grows past the visible height when large text needs it, and the scroll view around it takes over.
nonisolated struct PracticeLayout: Layout {
    /// The visible space, without the safe area.
    let viewport: CGSize
    /// How much of it the result covers, from the bottom. Only for the phone arrangement: the others have room for both.
    var covered: CGFloat = 0
    /// What a phone keeps free for the status. Two lines need 40.
    var statusRoom: CGFloat = 40

    private struct Parts {
        let goal, board, strip, status, tools: LayoutSubview

        init(_ subviews: Subviews) {
            goal = subviews[0]
            board = subviews[1]
            strip = subviews[2]
            status = subviews[3]
            tools = subviews[4]
        }
    }

    private struct Plan {
        var frames: [(view: LayoutSubview, frame: CGRect)] = []
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: viewport.width, height: plan(Parts(subviews)).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in plan(Parts(subviews)).frames {
            view.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func plan(_ parts: Parts) -> Plan {
        switch PracticeArrangement(viewport) {
        case .phone: phone(parts)
        case .tall: tall(parts)
        case .wide: wide(parts)
        }
    }

    private func height(_ view: LayoutSubview, width: CGFloat) -> CGFloat {
        view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }

    // MARK: Arrangements

    private func phone(_ parts: Parts) -> Plan {
        let width = viewport.width
        let barWidth = width - 2 * Spacing.medium
        let textWidth = width - 2 * Spacing.large
        let goal = height(parts.goal, width: textWidth)
        let strip = height(parts.strip, width: barWidth)
        let status = height(parts.status, width: textWidth)
        let tools = height(parts.tools, width: textWidth)

        // Everything above the status is placed as if the status always filled its room, so the board stays
        // where it is whatever the status says.
        let bars = strip + tools + Spacing.medium + Spacing.small
        let board = min(width, max(260, viewport.height - bars - goal - statusRoom))
        let aroundGoal = max(0, viewport.height - bars - board - goal - statusRoom) * 0.42
        let left = viewport.height - bars - board - goal - aroundGoal
        // A longer status first takes the space under the tools.
        let below = min(Spacing.small, max(0, Spacing.small + left - status))

        var plan = Plan()
        var y: CGFloat = 0
        func add(_ view: LayoutSubview, width: CGFloat, height: CGFloat, above: CGFloat = 0, below: CGFloat = 0) {
            y += above
            plan.frames.append((view, CGRect(x: (viewport.width - width) / 2, y: y, width: width, height: height)))
            y += height + below
        }
        add(parts.goal, width: textWidth, height: goal, above: aroundGoal / 2, below: aroundGoal / 2)
        add(parts.board, width: board, height: board)
        if covered > 0 {
            plan.frames[1].frame = Self.uncovered(
                plan.frames[1].frame, top: Spacing.small, bottom: viewport.height - covered - Spacing.medium
            )
        }
        add(parts.strip, width: barWidth, height: strip, above: Spacing.medium)
        add(parts.status, width: textWidth, height: max(status, left))
        add(parts.tools, width: textWidth, height: tools, below: below)
        plan.height = y
        return plan
    }

    /// Puts the board in the middle of the space above the result, and makes it smaller when it does not fit there.
    /// A king is often mated on the first rank, and the player wants to see it.
    static func uncovered(_ board: CGRect, top: CGFloat, bottom: CGFloat) -> CGRect {
        // With very large text the result fills the screen, and a tiny board would help nobody.
        let side = min(board.width, max(bottom - top, board.width * 0.5))
        let y = max(top, (top + bottom - side) / 2)
        return CGRect(x: board.midX - side / 2, y: y, width: side, height: side)
    }

    private func tall(_ parts: Parts) -> Plan {
        let margin = Spacing.extraLarge
        let width = viewport.width - 2 * margin
        let column = (width - margin) / 2
        let goal = height(parts.goal, width: column)
        let status = height(parts.status, width: column)
        let strip = height(parts.strip, width: column)
        let tools = height(parts.tools, width: column)
        let controls = max(goal + status, strip + Spacing.extraLarge + tools, 160)

        let board = min(width, max(300, viewport.height - 220 - 3 * margin))
        let used = board + controls + 3 * margin
        let spare = max(0, viewport.height - used)
        let boardTop = margin + spare * 0.3
        let top = boardTop + board + margin + spare * 0.15
        let bottom = top + controls
        let rightX = margin + column + margin

        var plan = Plan()
        plan.frames = [
            (parts.board, CGRect(x: (viewport.width - board) / 2, y: boardTop, width: board, height: board)),
            (parts.goal, CGRect(x: margin, y: top, width: column, height: goal)),
            (parts.status, CGRect(x: margin, y: top + goal, width: column, height: controls - goal)),
            (parts.strip, CGRect(x: rightX, y: top, width: column, height: strip)),
            (parts.tools, CGRect(x: rightX, y: bottom - tools, width: column, height: tools))
        ]
        plan.height = max(viewport.height, used)
        return plan
    }

    /// How the width is shared when the board and the controls are side by side.
    struct Sides {
        /// Enough height for the goal to stay above the result.
        let isRoomy: Bool
        /// Around everything, and between the two sides.
        let margin: CGFloat
        let top: CGFloat
        let board: CGFloat
        let boardX: CGFloat
        let column: CGFloat
        let columnX: CGFloat

        /// The space below the column.
        var bottom: CGFloat { isRoomy ? margin : 0 }

        init(viewport: CGSize) {
            isRoomy = viewport.height >= 550
            margin = isRoomy ? Spacing.extraLarge : Spacing.large
            top = isRoomy ? Spacing.medium : Spacing.tight
            board = min(viewport.height - top - (isRoomy ? margin : 0), viewport.width * 0.62)
            column = min(420, viewport.width - board - margin - (isRoomy ? 2 * margin : 0))
            boardX = (viewport.width - board - column - margin) / 2
            columnX = boardX + board + margin
        }
    }

    private func wide(_ parts: Parts) -> Plan {
        let sides = Sides(viewport: viewport)
        let gap = sides.isRoomy ? Spacing.extraLarge : Spacing.medium
        let (board, column, top) = (sides.board, sides.column, sides.top)
        let available = viewport.height - top - sides.bottom

        let goal = height(parts.goal, width: column)
        let strip = height(parts.strip, width: column)
        let status = height(parts.status, width: column)
        let tools = height(parts.tools, width: column)
        let content = goal + strip + status + tools + 3 * gap
        let columnHeight = max(board, content)
        let boardTop = top + (available - board) / 2

        var plan = Plan()
        var y = columnHeight > board ? top : boardTop
        func add(_ view: LayoutSubview, height: CGFloat, below: CGFloat = 0) {
            plan.frames.append((view, CGRect(x: sides.columnX, y: y, width: column, height: height)))
            y += height + below
        }
        add(parts.goal, height: goal, below: gap)
        add(parts.strip, height: strip, below: gap)
        add(parts.status, height: status + columnHeight - content, below: gap)
        add(parts.tools, height: tools)
        plan.frames.append((parts.board, CGRect(x: sides.boardX, y: boardTop, width: board, height: board)))
        plan.height = max(viewport.height, y + sides.bottom)
        return plan
    }
}
