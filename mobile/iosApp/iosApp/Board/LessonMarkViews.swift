@preconcurrency import EndgameCore
import SwiftUI

// What a lesson draws on its board to explain a step. The shapes fill the board and measure in squares, so they grow
// with it. With Reduce Motion they change at once.

/// The part of the board that a step is about. It glides to the next one, and fades in place when it comes or goes.
struct MarkedArea: View {
    enum Layer {
        /// Lightens the squares. Belongs under the last move.
        case veil
        /// Belongs over the last move.
        case outline
    }

    let layer: Layer
    let area: LessonArea?
    let geometry: BoardGeometry

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let squares = area.map(geometry.rect)
        ZStack {
            if let squares {
                shape(squares)
                    .animation(reduceMotion ? nil : Motion.move, value: squares)
                    .transition(.opacity)
            }
        }
        // Also without a mark, so nothing changes its size when one comes or goes.
        .frame(width: geometry.side, height: geometry.side)
        .clipped()
        .animation(reduceMotion ? nil : Motion.change, value: squares == nil)
    }

    @ViewBuilder private func shape(_ squares: CGRect) -> some View {
        switch layer {
        case .veil: AreaVeil(squares: squares).fill(palette.board.areaVeil)
        case .outline: AreaOutline(squares: squares).fill(palette.board.lessonMark)
        }
    }
}

/// Single squares that matter, each with brackets in its corners.
struct MarkedSquares: View {
    let squares: [Square]
    let geometry: BoardGeometry

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(squares, id: \.index) { square in
                SquareCorners(square: geometry.rect(square)).fill(palette.board.lessonMark).transition(.opacity)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .animation(reduceMotion ? nil : Motion.change, value: squares)
    }
}

/// The ways that pieces go or look. Belongs under the pieces, because an arrow starts below its own.
struct MarkedWays: View {
    let arrows: [[Square]]
    let position: Board
    let geometry: BoardGeometry

    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(arrows, id: \.self) { way in
                let endsAtPiece = way.last.flatMap(position.piece) != nil
                WayArrow(way: way, endsAtPiece: endsAtPiece, geometry: geometry)
                    .fill(palette.board.lessonMark)
                    // The same arrow stays, and only its tip makes room for a piece.
                    .animation(reduceMotion ? nil : Motion.move, value: endsAtPiece)
                    .transition(.opacity)
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .animation(reduceMotion ? nil : Motion.change, value: arrows)
    }
}

extension BoardGeometry {
    /// The square, in squares from the top left as the player sees the board.
    func rect(_ square: Square) -> CGRect {
        CGRect(x: column(of: square), y: row(of: square), width: 1, height: 1)
    }

    func rect(_ area: LessonArea) -> CGRect { rect(area.corner).union(rect(area.opposite)) }
}

// MARK: Shapes

/// From squares to points, for a board that fills `rect`.
private nonisolated extension Path {
    func scaled(to rect: CGRect) -> Path { applying(CGAffineTransform(scaleX: rect.width / 8, y: rect.width / 8)) }

    /// Scales before it draws the line, because round ends get rough on a line that is thinner than a point.
    func stroked(_ style: StrokeStyle, scaledTo rect: CGRect) -> Path {
        var style = style
        style.lineWidth *= rect.width / 8
        style.dash = style.dash.map { $0 * rect.width / 8 }
        return scaled(to: rect).strokedPath(style)
    }
}

nonisolated struct AreaVeil: Shape {
    var squares: CGRect
    var animatableData: CGRect.AnimatableData {
        get { squares.animatableData }
        set { squares.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // Up to the outer edge of the outline.
        let edge = -AreaOutline.width / 2
        return AreaOutline.path(around: squares.insetBy(dx: edge, dy: edge)).scaled(to: rect)
    }
}

/// Runs along the middle of the lines between the squares. Half of it is cut off at the edges of the board, which
/// leaves the coordinates free.
nonisolated struct AreaOutline: Shape {
    static let width = 0.065

    var squares: CGRect
    var animatableData: CGRect.AnimatableData {
        get { squares.animatableData }
        set { squares.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Self.path(around: squares).stroked(StrokeStyle(lineWidth: Self.width, dash: [0.22, 0.12]), scaledTo: rect)
    }

    /// Clockwise from the top left, where the pattern of the dashes begins.
    static func path(around area: CGRect) -> Path {
        let radius = 0.08
        let corners = [
            CGPoint(x: area.maxX, y: area.minY), CGPoint(x: area.maxX, y: area.maxY),
            CGPoint(x: area.minX, y: area.maxY), CGPoint(x: area.minX, y: area.minY)
        ]
        return Path { path in
            path.move(to: CGPoint(x: area.minX + radius, y: area.minY))
            for (corner, next) in zip(corners, corners.dropFirst() + corners.prefix(1)) {
                path.addArc(tangent1End: corner, tangent2End: next, radius: radius)
            }
            path.closeSubpath()
        }
    }
}

/// Brackets in the corners of a square, except where the board has a coordinate.
nonisolated struct SquareCorners: Shape {
    let square: CGRect

    func path(in rect: CGRect) -> Path {
        let inside = square.insetBy(dx: 0.08, dy: 0.08)
        let arm = 0.22
        return Path { path in
            func bracket(_ x: CGFloat, _ y: CGFloat, _ across: CGFloat, _ down: CGFloat) {
                path.move(to: CGPoint(x: x, y: y + down))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + across, y: y))
            }
            let hasRank = square.minX == 0
            let hasFile = square.maxY == 8
            if !hasRank { bracket(inside.minX, inside.minY, arm, arm) }
            bracket(inside.maxX, inside.minY, -arm, arm)
            bracket(inside.minX, inside.maxY, arm, -arm)
            if !hasFile { bracket(inside.maxX, inside.maxY, -arm, -arm) }
        }
        .stroked(StrokeStyle(lineWidth: 0.06), scaledTo: rect)
    }
}

/// A thin line with a small open head. It starts under its piece and may bend.
nonisolated struct WayArrow: Shape {
    /// In squares from the top left.
    let middles: [CGPoint]
    /// How far before the last middle the tip is.
    var room: Double
    var animatableData: Double {
        get { room }
        set { room = newValue }
    }

    var points: [CGPoint] {
        guard let end = middles.last, let before = middles.dropLast().last else { return [] }
        let part = room / hypot(end.x - before.x, end.y - before.y)
        let tip = CGPoint(x: end.x - (end.x - before.x) * part, y: end.y - (end.y - before.y) * part)
        return middles.dropLast() + [tip]
    }

    func path(in rect: CGRect) -> Path {
        let points = points
        guard let tip = points.last, let before = points.dropLast().last else { return Path() }
        let back = atan2(before.y - tip.y, before.x - tip.x)
        let sides = [-1.0, 1].map { side in
            let angle = back + side * 42 * .pi / 180
            return CGPoint(x: tip.x + 0.24 * cos(angle), y: tip.y + 0.24 * sin(angle))
        }
        return Path { path in
            path.addLines(points)
            path.addLines([sides[0], tip, sides[1]])
        }
        .stroked(StrokeStyle(lineWidth: 0.075, lineCap: .round, lineJoin: .round), scaledTo: rect)
    }
}

extension WayArrow {
    @MainActor init(way: [Square], endsAtPiece: Bool, geometry: BoardGeometry) {
        self.init(
            middles: way.map(geometry.rect).map { CGPoint(x: $0.midX, y: $0.midY) },
            // It stops before a piece, and otherwise a little past the middle, so the head looks centred. A way that
            // comes back ends in the very middle, where it began.
            room: endsAtPiece ? 0.4 : way.first == way.last ? 0 : -0.06
        )
    }
}
