@preconcurrency import EndgameCore

/// Everything that the page "How to approach it" draws.
struct ApproachScreenState: Equatable {
    /// The name of the subcategory.
    var title: String
    /// `nil` when there are only classic lessons.
    var text: ApproachText?
    /// Where to read on.
    var classicLessons: ClassicLessonsSummary?
    var main: ApproachMainStep
}

struct ApproachText: Equatable {
    /// The example.
    var line: LessonLineState
    /// Comes before the goal and stands out.
    var goalStart: String
    var goal: String
    var steps: [ApproachStepSummary]
    var mistake: LessonMistake
    /// That the text was written with AI, and how far to trust it.
    var aiNote: String
}

struct ApproachStepSummary: Identifiable, Equatable {
    /// The step's place in the plan or the checklist.
    let id: Int
    /// Only in a checklist.
    var question: String?
    var text: String
    /// The classic lessons that answer the question.
    var lessons: [LessonSummary]
    /// The lessons show, and not only their names.
    var isOpen: Bool
}

struct ClassicLessonsSummary: Equatable {
    var title: String
    /// What the lessons help with, if that needs words.
    var note: String?
    var lessons: [LessonSummary]
}

/// The row that leads to the page.
struct ApproachRowSummary: Equatable {
    /// The name of the subcategory.
    var subcategory: String
    var detail: String
}

/// What the main button does.
enum ApproachMainStep: Equatable {
    case play(PositionId)
    /// Leads back to the game that the page covers.
    case goBack(PositionId)
}

enum ApproachAction: Equatable {
    case step(MoveStep)
    /// Shows the lessons of a step, or hides them.
    case toggle(ApproachStepSummary.ID)
    case openLesson(LessonSummary.ID)
    case main
}
