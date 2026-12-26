@preconcurrency import EndgameCore

/// What the practice screen opens with.
enum PracticeStart: Hashable {
    case position(PositionId)
    case matePuzzle(fen: String, mateIn: Int)
    case custom(fen: String, goal: Goal)

    /// Only positions from the catalogue count towards the player's progress.
    var isRecorded: Bool {
        if case .position = self { true } else { false }
    }
}
