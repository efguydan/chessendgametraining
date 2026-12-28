/// Everything a lesson's screen draws.
struct LessonScreenState: Equatable {
    var title: String
    var otherNames: String?
    var paragraphs: [String]
    var mistake: LessonMistake
    /// That the text was written with AI, and how far to trust it.
    var aiNote: String

    /// The main line.
    var line: LessonLineState

    var positions: [LessonPositionSummary]
    var main: LessonMainStep

    var solvedCount: Int { positions.count(where: \.isSolved) }
}

struct LessonMistake: Equatable {
    /// "The typical mistake", or empty when the text begins otherwise.
    let start: String
    let rest: String
}

struct LessonPositionSummary: Identifiable, Equatable {
    /// The position's place in the lesson.
    let id: Int
    var title: String
    var goal: String
    var isSolved: Bool
}

/// What the main button does.
enum LessonMainStep: Equatable {
    /// Plays a position, by its place in the lesson.
    case position(Int)
    case nextLesson(String)
}

enum LessonAction: Equatable {
    case step(MoveStep)
    case openPosition(Int)
    case main
}
