@preconcurrency import EndgameCore

/// What the practice screen opens with.
enum PracticeStart: Hashable {
    case position(PositionId)
    case lesson(LessonPositionId)
    case matePuzzle(fen: String, mateIn: Int)
    case custom(fen: String, goal: Goal)

    var isInLesson: Bool {
        if case .lesson = self { true } else { false }
    }

    /// Only positions from the catalogue and from lessons count towards the player's progress.
    var isRecorded: Bool {
        switch self {
        case .position, .lesson: true
        case .matePuzzle, .custom: false
        }
    }
}
