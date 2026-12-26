@preconcurrency import EndgameCore

/// What a board shows.
struct BoardContent: Equatable {
    var position: Board
    var sprites: [PieceSprite]
    var isFlipped = false
    var lastMove: Move?
    var hint: Move?
    /// The piece the player has chosen to move.
    var selected: Square?
    /// What the player can do now. Empty while they have to wait.
    var legalMoves: [Move] = []
    /// A pawn waiting for the player to choose what it becomes.
    var promotion: Promotion?

    struct Promotion: Equatable {
        let from: Square
        let to: Square
        let side: Side
        let choices: [PieceKind]
    }

    var checkedKing: Square? { position.isCheck ? position.kingSquare(of: position.sideToMove) : nil }

    /// Where the chosen piece can go.
    var destinations: Set<Square> {
        guard let selected else { return [] }
        return Set(legalMoves.filter { $0.from == selected }.map(\.to))
    }

    /// Not while a pawn is waiting for the player's choice.
    func canPickUp(_ square: Square) -> Bool { promotion == nil && legalMoves.contains { $0.from == square } }

    /// A position to look at, not to play.
    init(still position: Board, isFlipped: Bool = false, lastMove: Move? = nil) {
        self.position = position
        self.isFlipped = isFlipped
        self.lastMove = lastMove
        sprites = PieceSprites(position).all
    }

    init(position: Board, sprites: [PieceSprite]) {
        self.position = position
        self.sprites = sprites
    }
}

/// What a player does on the board.
enum BoardAction: Equatable {
    case tap(Square)
    case drop(from: Square, to: Square?)
    case promote(PieceKind)
    case cancelPromotion
}
