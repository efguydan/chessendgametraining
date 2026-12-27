@preconcurrency import EndgameCore

/// Everything Home draws.
struct HomeScreenState: Equatable {
    var next: NextPosition
    var lessons: LessonsSummary
    var categories: [CategorySummary]
    /// The lengths of mate puzzles, in moves.
    var puzzles: [Int]
}

/// The position on the first card: the last one opened, or the first of all.
struct NextPosition: Equatable {
    var id: PositionId
    var title: String
    var detail: String
    var action: String
    var board: BoardContent
}

/// How many lessons are finished.
struct LessonsSummary: Equatable {
    var finished: Int
    var total: Int

    var fraction: Double { total == 0 ? 0 : Double(finished) / Double(total) }
}

struct CategorySummary: Identifiable, Equatable {
    /// The category's place in the catalogue.
    let id: Int
    var name: String
    var pieces: [Piece]
    var solved: Int
    var total: Int

    var fraction: Double { total == 0 ? 0 : Double(solved) / Double(total) }
}

enum HomeAction: Equatable {
    case openNext
    case openLessons
    case openCategory(Int)
    case random
    case puzzle(mateIn: Int)
    case settings
}
