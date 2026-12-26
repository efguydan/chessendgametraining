@preconcurrency import EndgameCore

/// A piece on screen. It keeps its `id` from move to move, so it can slide.
struct PieceSprite: Identifiable, Equatable {
    let id: Int
    var piece: Piece
    var square: Square
    /// Goes up with every change, so the piece that moved last passes over the others.
    var lastMoved = 0
}

/// Follows which piece is which from one position to the next.
struct PieceSprites: Equatable {
    private(set) var all: [PieceSprite] = []
    private(set) var position: Board
    private var nextID = 0
    private var changes = 0

    init(_ board: Board) {
        position = board
        add(board.pieces)
    }

    /// Shows a different game: every piece is new.
    mutating func replace(with board: Board) {
        position = board
        all = []
        add(board.pieces)
    }

    /// Shows another position of the same game, in either direction and any number of moves away.
    mutating func update(to board: Board) {
        var arriving = board.pieces
        var leaving: [PieceSprite] = []
        var kept: [PieceSprite] = []
        position = board
        changes += 1

        for sprite in all {
            if let index = arriving.firstIndex(where: { $0.square == sprite.square && $0.piece == sprite.piece }) {
                arriving.remove(at: index)
                kept.append(sprite)
            } else {
                leaving.append(sprite)
            }
        }

        // The same piece went to the nearest square where one like it has appeared.
        for sprite in leaving {
            let candidates = arriving.indices.filter { arriving[$0].piece == sprite.piece }
            guard let index = candidates.min(by: {
                sprite.square.distance(to: arriving[$0].square) < sprite.square.distance(to: arriving[$1].square)
            }) else { continue }
            move(sprite, to: arriving.remove(at: index))
        }

        // A promotion, or taking one back: a pawn and another piece swap places near the last rank.
        for sprite in leaving {
            guard let index = arriving.firstIndex(where: { sprite.isPromotion(to: $0) }) else { continue }
            move(sprite, to: arriving.remove(at: index))
        }

        all = kept.sorted { $0.id < $1.id }
        add(arriving)

        func move(_ sprite: PieceSprite, to placed: PlacedPiece) {
            leaving.removeAll { $0.id == sprite.id }
            var moved = sprite
            moved.piece = placed.piece
            moved.square = placed.square
            moved.lastMoved = changes
            kept.append(moved)
        }
    }

    private mutating func add(_ pieces: [PlacedPiece]) {
        for placed in pieces {
            all.append(PieceSprite(id: nextID, piece: placed.piece, square: placed.square))
            nextID += 1
        }
    }
}

private extension PieceSprite {
    func isPromotion(to placed: PlacedPiece) -> Bool {
        let isOnePawn = (piece.kind == .pawn) != (placed.piece.kind == .pawn)
        guard piece.side == placed.piece.side, isOnePawn else { return false }
        return abs(square.file - placed.square.file) <= 1 && abs(square.rank - placed.square.rank) == 1
    }
}

private extension Square {
    func distance(to other: Square) -> Int32 {
        let files = file - other.file
        let ranks = rank - other.rank
        return files * files + ranks * ranks
    }
}
