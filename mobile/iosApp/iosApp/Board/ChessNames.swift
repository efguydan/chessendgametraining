@preconcurrency import EndgameCore

// Chess in words, for the screen and for VoiceOver.

extension Side {
    var name: String {
        switch self {
        case .white: "White"
        case .black: "Black"
        }
    }
}

extension PieceKind {
    var name: String {
        switch self {
        case .pawn: "pawn"
        case .knight: "knight"
        case .bishop: "bishop"
        case .rook: "rook"
        case .queen: "queen"
        case .king: "king"
        }
    }
}

extension Piece {
    var name: String { "\(side.name) \(kind.name)" }
}

extension Square {
    static let all = (0..<64).map { Square(index: Int32($0)) }

    var name: String { fileName + rankName }
}

extension PlayedMove {
    /// The move as a person would say it, such as "rook takes f4, check".
    var spoken: String {
        guard let arrived = board.piece(at: move.to) else { return san }
        let ending = san.hasSuffix("#") ? ", checkmate" : san.hasSuffix("+") ? ", check" : ""
        if san.hasPrefix("O-O-O") { return "castles queen side" + ending }
        if san.hasPrefix("O-O") { return "castles king side" + ending }

        let mover = move.promotion == nil ? arrived.kind : .pawn
        let promotion = move.promotion.map { ", promotes to \($0.name)" } ?? ""
        return "\(mover.name) \(isCapture ? "takes" : "to") \(move.to.name)\(promotion)\(ending)"
    }
}

extension Board {
    /// Where every piece stands, such as "White: king g3, rook d1. Black: king c6."
    var spokenPosition: String {
        [Side.white, .black].map { side in
            let pieces = pieces.filter { $0.piece.side == side }
                .sorted { $0.piece.kind.ordinal > $1.piece.kind.ordinal }
                .map { "\($0.piece.kind.name) \($0.square.name)" }
            return "\(side.name): \(pieces.joined(separator: ", "))."
        }
        .joined(separator: " ")
    }
}

private extension PieceKind {
    var ordinal: Int { PieceKind.allCases.firstIndex(of: self) ?? 0 }
}
