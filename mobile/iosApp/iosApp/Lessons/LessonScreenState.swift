/// Everything a lesson's screen draws.
struct LessonScreenState: Equatable {
    var title: String
    var otherNames: String?
    var paragraphs: [String]
    var mistake: LessonMistake
    /// That the text was written with AI, and how far to trust it.
    var aiNote: String

    var board: BoardContent
    /// The main line.
    var strip: [MoveStripItem]
    /// The move that led to the shown position. `nil` at the start.
    var currentMove: Int32?
    /// What to say at the start and after each move.
    var notes: [LessonNote]
    /// The one for the shown position.
    var note: LessonNote

    var positions: [LessonPositionSummary]
    var main: LessonMainStep

    var canStepBack: Bool { currentMove != nil }
    var canStepForward: Bool { currentMove != strip.last?.id }
    var solvedCount: Int { positions.count(where: \.isSolved) }
}

struct LessonNote: Equatable {
    let text: String
    let spoken: String
    /// It only says which move was played, because the lesson has nothing to say about it.
    let isAboutTheMove: Bool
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
