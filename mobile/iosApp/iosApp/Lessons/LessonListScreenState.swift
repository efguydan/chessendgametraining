/// Everything the list of lessons draws.
struct LessonListScreenState: Equatable {
    var groups: [LessonGroupSummary]
}

struct LessonGroupSummary: Identifiable, Equatable {
    let id: String
    var name: String
    var lessons: [LessonSummary]
}

struct LessonSummary: Identifiable, Equatable {
    let id: String
    var name: String
    var idea: String
    /// The first position.
    var board: BoardContent
    var solved: Int
    var total: Int

    var fraction: Double { total == 0 ? 0 : Double(solved) / Double(total) }
}
