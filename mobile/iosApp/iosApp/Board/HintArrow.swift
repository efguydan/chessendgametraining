@preconcurrency import EndgameCore
import SwiftUI

/// Points out a suggested move.
nonisolated struct HintArrow: Shape {
    let start: CGPoint
    let end: CGPoint
    let square: CGFloat

    func path(in rect: CGRect) -> Path {
        let length = hypot(end.x - start.x, end.y - start.y)
        guard length > 0 else { return Path() }
        let unit = square / 48.75
        let direction = CGVector(dx: (end.x - start.x) / length, dy: (end.y - start.y) / length)

        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(
                x: start.x + direction.dx * along - direction.dy * across,
                y: start.y + direction.dy * along + direction.dx * across
            )
        }

        let tip = length + 8 * unit
        let neck = tip - 24 * unit
        var shaft = Path()
        shaft.move(to: start)
        shaft.addLine(to: point(neck + 1, 0))
        var head = Path()
        head.addLines([point(tip, 0), point(neck, 15 * unit), point(neck, -15 * unit)])
        head.closeSubpath()
        return shaft
            .strokedPath(StrokeStyle(lineWidth: 10 * unit, lineCap: .round))
            .union(head)
    }
}

extension HintArrow {
    @MainActor init(move: Move, geometry: BoardGeometry) {
        self.init(
            start: geometry.center(of: move.from), end: geometry.center(of: move.to), square: geometry.square
        )
    }
}
