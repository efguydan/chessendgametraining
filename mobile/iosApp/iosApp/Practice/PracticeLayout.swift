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

    /// Whether the board has the whole width to itself. A closed iPhone Duo is too low for that, so its board has the
    /// same round corners as beside the controls.
    func boardReachesEdges(safeArea: EdgeInsets) -> Bool { self == .phone && !safeArea.hasBarAtOneSide }
}

nonisolated extension EdgeInsets {
    /// An iPhone Duo has its bar at one side, closed or on its side. Other iPhones have the same space on both.
    var hasBarAtOneSide: Bool { (leading > 0) != (trailing > 0) }
}

/// Places the goal, board, move strip, status and tools, in that order.
///
/// One layout covers every arrangement, so the views keep their identity and move smoothly when the device turns.
/// It grows past the visible height when large text needs it, and the scroll view around it takes over.
nonisolated struct PracticeLayout: Layout {
    /// The visible space, without the safe area.
    let viewport: CGSize
    var safeArea = EdgeInsets()
    /// What a phone keeps free for the status. Two lines need 40.
    var statusRoom: CGFloat = 40

    /// Very large text does not make the board on a phone smaller than this.
    private static let leastBoard: CGFloat = 260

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
        var barWidth = width - 2 * Spacing.medium
        var textWidth = width - 2 * Spacing.large
        // A closed iPhone Duo is too low for a board from edge to edge, so the goal keeps away from its corners.
        let gap = safeArea.hasBarAtOneSide ? Spacing.small : 0
        var goal: CGFloat = 0, strip: CGFloat = 0, tools: CGFloat = 0, bars: CGFloat = 0, board: CGFloat = 0
        func measure() {
            goal = height(parts.goal, width: textWidth)
            strip = height(parts.strip, width: barWidth)
            tools = height(parts.tools, width: textWidth)
            // Everything above the status is placed as if the status always filled its room, so the board stays
            // where it is whatever the status says.
            bars = strip + tools + Spacing.medium + Spacing.small
            board = min(width, max(Self.leastBoard, viewport.height - bars - goal - gap - statusRoom))
        }
        measure()
        if safeArea.hasBarAtOneSide, board > Self.leastBoard {
            // Everything is as wide as the board there, unless large text would then take more lines from the board. A
            // board that is as small as it gets has none to give, so the text keeps the whole width.
            let (widths, side) = ((barWidth, textWidth), board)
            (barWidth, textWidth) = (side, side)
            measure()
            if board < side {
                (barWidth, textWidth) = widths
                measure()
            }
        }
        let status = height(parts.status, width: textWidth)
        let aroundGoal = max(0, viewport.height - bars - board - goal - gap - statusRoom) * 0.42
        let left = viewport.height - bars - board - goal - gap - aroundGoal
        // A longer status first takes the space under the tools.
        let below = min(Spacing.small, max(0, Spacing.small + left - status))

        var plan = Plan()
        var y: CGFloat = 0
        func add(_ view: LayoutSubview, width: CGFloat, height: CGFloat, above: CGFloat = 0, below: CGFloat = 0) {
            y += above
            plan.frames.append((view, CGRect(x: (viewport.width - width) / 2, y: y, width: width, height: height)))
            y += height + below
        }
        add(parts.goal, width: textWidth, height: goal, above: aroundGoal / 2, below: aroundGoal / 2 + gap)
        add(parts.board, width: board, height: board)
        add(parts.strip, width: barWidth, height: strip, above: Spacing.medium)
        add(parts.status, width: textWidth, height: max(status, left))
        add(parts.tools, width: textWidth, height: tools, below: below)
        plan.height = y
        return plan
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
        /// In the middle of the height.
        let boardTop: CGFloat
        let column: CGFloat
        let columnX: CGFloat

        /// The space below the column.
        var bottom: CGFloat { isRoomy ? margin : 0 }

        /// What the controls get at least, as long as the board keeps `leastShare` of the width. On an open iPhone Duo
        /// on its side they would otherwise get less, and with this width the fold is close to an edge between files.
        private static let leastColumn: CGFloat = 280
        private static let leastShare: CGFloat = 0.55

        init(viewport: CGSize, safeArea: EdgeInsets = EdgeInsets()) {
            isRoomy = viewport.height >= 500
            margin = isRoomy ? Spacing.extraLarge : Spacing.large
            top = isRoomy ? Spacing.medium : Spacing.tight
            // A closed iPhone Duo has its bar on one side, and no safe area on the other. The board makes room for a
            // margin there, because the controls have no width to spare.
            let left = !isRoomy && safeArea.leading == 0 && safeArea.trailing > 0 ? Spacing.medium : 0
            let right = !isRoomy && safeArea.trailing == 0 && safeArea.leading > 0 ? Spacing.medium : 0
            // A low window on an iPad has no safe area on either side. The only iPhone without one is an SE, which is
            // 667 wide, or 568 with Display Zoom, and almost twice as wide as high. A narrow window takes the margins
            // from the board as well.
            let isWindow = !isRoomy && safeArea.leading == 0 && safeArea.trailing == 0
                && (viewport.width > 667 || viewport.width < 1.8 * viewport.height)
            let edge = isWindow ? Spacing.medium : 0
            let width = viewport.width - 2 * edge
            let height = viewport.height - top - (isRoomy ? margin : 0)
            var side = min(height, viewport.width * 0.62 - 2 * edge) - left - right
            if isRoomy {
                side = min(side, max(viewport.width * Self.leastShare, viewport.width - 3 * margin - Self.leastColumn))
            }
            board = side
            boardTop = top + (height - side) / 2
            column = min(420, width - board - margin - (isRoomy ? 2 * margin : left + right))
            boardX = edge + left + (width - left - right - board - column - margin) / 2
            columnX = boardX + board + margin
        }
    }

    private func wide(_ parts: Parts) -> Plan {
        let sides = Sides(viewport: viewport, safeArea: safeArea)
        let gap = sides.isRoomy ? Spacing.extraLarge : Spacing.medium
        let (board, column) = (sides.board, sides.column)

        let goal = height(parts.goal, width: column)
        let strip = height(parts.strip, width: column)
        let status = height(parts.status, width: column)
        let tools = height(parts.tools, width: column)
        let content = goal + strip + status + tools + 3 * gap
        let columnHeight = max(board, content)

        var plan = Plan()
        var y = columnHeight > board ? sides.top : sides.boardTop
        func add(_ view: LayoutSubview, height: CGFloat, below: CGFloat = 0) {
            plan.frames.append((view, CGRect(x: sides.columnX, y: y, width: column, height: height)))
            y += height + below
        }
        add(parts.goal, height: goal, below: gap)
        add(parts.strip, height: strip, below: gap)
        add(parts.status, height: status + columnHeight - content, below: gap)
        add(parts.tools, height: tools)
        plan.frames.append((parts.board, CGRect(x: sides.boardX, y: sides.boardTop, width: board, height: board)))
        plan.height = max(viewport.height, y + sides.bottom)
        return plan
    }
}
