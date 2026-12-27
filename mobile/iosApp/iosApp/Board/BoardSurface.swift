@preconcurrency import EndgameCore
import SwiftUI

/// The squares, their marks and the coordinates: everything under the pieces.
struct BoardSurface: View {
    let content: BoardContent
    let geometry: BoardGeometry
    let premoves: PremoveMarks
    /// The square under a dragged piece.
    var hovered: Square?
    var showsCoordinates = true

    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            palette.board.darkSquare
            LightSquares().fill(palette.board.lightSquare)
            MarkedArea(layer: .veil, area: content.lessonMarks?.area, geometry: geometry)
            marks
            MarkedArea(layer: .outline, area: content.lessonMarks?.area, geometry: geometry)
            MarkedSquares(squares: content.lessonMarks?.squares ?? [], geometry: geometry)
            if showsCoordinates { BoardCoordinates(geometry: geometry) }
            MarkedWays(arrows: content.lessonMarks?.arrows ?? [], position: content.position, geometry: geometry)
            destinations
        }
        .frame(width: geometry.side, height: geometry.side)
        .accessibilityHidden(true)
    }

    private var markedSquares: [Square] {
        var squares = content.lastMove.map { [$0.from, $0.to] } ?? []
        if !content.isPremoving, let selected = content.selected, !squares.contains(selected) {
            squares.append(selected)
        }
        return squares
    }

    private var marks: some View {
        ZStack {
            ForEach(markedSquares, id: \.index) { square in
                Rectangle()
                    .fill(square.isLight ? palette.board.lightSquareMarked : palette.board.darkSquareMarked)
                    .frame(width: geometry.square, height: geometry.square)
                    .position(geometry.center(of: square))
                    .transition(.opacity)
            }
            PremoveSquares(content: content, marks: premoves, geometry: geometry)
            if let king = content.checkedKing {
                Rectangle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: palette.board.check, location: 0.3),
                                .init(color: palette.board.check.opacity(0), location: 0.74)
                            ],
                            center: .center, startRadius: 0, endRadius: geometry.square * 0.707
                        )
                    )
                    .frame(width: geometry.square, height: geometry.square)
                    .position(geometry.center(of: king))
                    .id(king.index)
                    .transition(.opacity)
            }
        }
        .animation(Motion.change, value: markedSquares)
        .animation(Motion.change, value: content.checkedKing)
    }

    private var destinations: some View {
        let squares = content.destinations.sorted { $0.index < $1.index }
        return ZStack {
            ForEach(squares, id: \.index) { square in
                DestinationMark(
                    isCapture: content.position.piece(at: square) != nil,
                    isHovered: square == hovered,
                    color: content.isPremoving
                        ? palette.board.premoveDestination(onLightSquare: square.isLight) : palette.board.destination,
                    size: geometry.square
                )
                .position(geometry.center(of: square))
                .transition(.opacity)
            }
        }
        .animation(Motion.press, value: squares)
        .animation(Motion.press, value: hovered)
    }
}

private struct DestinationMark: View {
    let isCapture: Bool
    let isHovered: Bool
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            if isHovered {
                Rectangle().strokeBorder(color, lineWidth: size * 0.08)
            } else if isCapture {
                Circle().strokeBorder(color, lineWidth: size * 0.08)
            } else {
                Circle().fill(color).frame(width: size * 0.26)
            }
        }
        .frame(width: size, height: size)
    }
}

/// a1 is dark, and so is the top right corner from either side, so flipping changes nothing.
private nonisolated struct LightSquares: Shape {
    func path(in rect: CGRect) -> Path {
        let size = CGSize(width: rect.width / 8, height: rect.height / 8)
        return Path { path in
            for row in 0..<8 {
                for column in 0..<8 where (row + column).isMultiple(of: 2) {
                    path.addRect(CGRect(
                        origin: CGPoint(x: CGFloat(column) * size.width, y: CGFloat(row) * size.height), size: size
                    ))
                }
            }
        }
    }
}

private struct BoardCoordinates: View {
    let geometry: BoardGeometry
    @Environment(\.palette) private var palette

    var body: some View {
        let inset = geometry.square * 0.05
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                let rank = Square(file: geometry.isFlipped ? 7 : 0, rank: Int32(geometry.isFlipped ? index : 7 - index))
                let file = Square(file: Int32(geometry.isFlipped ? 7 - index : index), rank: geometry.isFlipped ? 7 : 0)
                label(rank.rankName, on: rank, alignment: .topLeading, inset: inset)
                label(file.fileName, on: file, alignment: .bottomTrailing, inset: inset)
            }
        }
    }

    private func label(_ text: String, on square: Square, alignment: Alignment, inset: CGFloat) -> some View {
        Text(text)
            .font(.custom(FigtreeWeight.bold.fontName, fixedSize: geometry.square * 0.215))
            .foregroundStyle(square.isLight ? palette.board.coordinateOnLight : palette.board.coordinateOnDark)
            .padding(.horizontal, inset)
            .frame(width: geometry.square, height: geometry.square, alignment: alignment)
            .position(geometry.center(of: square))
            .contentTransition(.opacity)
    }
}
