@preconcurrency import EndgameCore

/// Where the queued premoves show on the board.
struct PremoveMarks: Equatable {
    /// A piece that a premove brings to a square.
    struct Arrival: Equatable {
        /// The place of the premove in the queue, from 1.
        let number: Int
        let piece: Piece
        /// Where the piece stands now.
        let origin: Square
    }

    struct Target: Equatable {
        let square: Square
        /// In the order of the queue. Never empty.
        let arrivals: [Arrival]
        /// What stands here now.
        let occupant: Piece?

        /// What to draw faded on the square: the piece that arrives last, unless it already stands there.
        var ghost: Piece? { arrivals.last.flatMap { $0.origin == square && occupant != nil ? nil : $0.piece } }
        /// Another piece stands here, so the ghost leaves room for it.
        var isShared: Bool { occupant != nil && ghost != nil }
    }

    /// Where pieces with a premove stand now.
    let starts: [Square]
    let targets: [Target]

    init(_ premoves: [Premove], on position: Board) {
        /// Where each piece on its way really stands, by the square the premoves have brought it to.
        var origins: [Square: Square] = [:]
        var arrivals: [Square: [Arrival]] = [:]
        var starts: Set<Square> = []

        func follow(_ move: Move, _ piece: Piece, number: Int) {
            let origin = if let start = origins.removeValue(forKey: move.from) { start } else { move.from }
            origins[move.to] = origin
            arrivals[move.to, default: []].append(Arrival(number: number, piece: piece, origin: origin))
            // The opponent may have taken the piece.
            if position.piece(at: origin)?.side == piece.side { starts.insert(origin) }
        }
        for (index, premove) in premoves.enumerated() {
            follow(premove.move, premove.piece, number: index + 1)
            if let rookMove = premove.rookMove {
                follow(rookMove, Piece(kind: .rook, side: premove.piece.side), number: index + 1)
            }
        }
        self.starts = starts.sorted { $0.index < $1.index }
        targets = arrivals.sorted { $0.key.index < $1.key.index }.map { square, arrivals in
            Target(square: square, arrivals: arrivals, occupant: position.piece(at: square))
        }
    }

    func target(at square: Square) -> Target? { targets.first { $0.square == square } }
}
