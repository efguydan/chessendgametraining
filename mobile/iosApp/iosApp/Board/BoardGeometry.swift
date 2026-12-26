import CoreGraphics
@preconcurrency import EndgameCore

/// Turns squares into points and back, for a board seen from either side.
struct BoardGeometry: Equatable {
    let side: CGFloat
    let isFlipped: Bool

    var square: CGFloat { side / 8 }

    func column(of square: Square) -> Int { isFlipped ? 7 - Int(square.file) : Int(square.file) }
    func row(of square: Square) -> Int { isFlipped ? Int(square.rank) : 7 - Int(square.rank) }

    func center(of square: Square) -> CGPoint {
        CGPoint(
            x: (CGFloat(column(of: square)) + 0.5) * self.square,
            y: (CGFloat(row(of: square)) + 0.5) * self.square
        )
    }

    /// `nil` outside the board.
    func square(at point: CGPoint) -> Square? {
        guard side > 0, (0..<side).contains(point.x), (0..<side).contains(point.y) else { return nil }
        let column = min(7, Int(point.x / square))
        let row = min(7, Int(point.y / square))
        return Square(file: Int32(isFlipped ? 7 - column : column), rank: Int32(isFlipped ? row : 7 - row))
    }

    /// The squares in reading order, from the top left.
    var squaresInReadingOrder: [Square] {
        (0..<64).map { index in
            let column = index % 8
            let row = index / 8
            return Square(file: Int32(isFlipped ? 7 - column : column), rank: Int32(isFlipped ? row : 7 - row))
        }
    }
}
