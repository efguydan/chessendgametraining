@preconcurrency import EndgameCore

/// What a board shows.
struct BoardContent: Equatable {
    var position: Board
    var sprites: [PieceSprite]
    var isFlipped = false
    var lastMove: Move?
    /// What VoiceOver says after the position, when `lastMove` came before the first move of the game.
    var spokenStepBefore: String?
    var hint: Move?
    /// The piece the player has chosen to move.
    var selected: Square?
    /// What the player can do now: legal moves, or premoves while the opponent thinks. Empty while they have to wait.
    var moves: [Move] = []
    /// `moves` are premoves.
    var isPremoving = false
    var premoves: [Premove] = []
    /// A pawn waiting for the player to choose what it becomes.
    var promotion: Promotion?
    /// What explains the step of a lesson. Only the board at the top of a lesson has any.
    var lessonMarks: LessonMarks?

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
        return Set(moves.filter { $0.from == selected }.map(\.to))
    }

    /// Not while a pawn is waiting for the player's choice.
    func canPickUp(_ square: Square) -> Bool { promotion == nil && moves.contains { $0.from == square } }

    /// What VoiceOver says about the whole board.
    var spoken: String {
        ["Chess board.", position.spokenPosition, spokenStepBefore].compactMap(\.self).joined(separator: " ")
    }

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
    /// Shows where the piece on a square can go.
    case pickUp(Square)
    case tap(Square)
    case drop(from: Square, to: Square?)
    case promote(PieceKind)
    case cancelPromotion
}
