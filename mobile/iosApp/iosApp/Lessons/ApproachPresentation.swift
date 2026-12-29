@preconcurrency import EndgameCore

/// Puts what the app has to say about a subcategory into words, and knows where it is. It keeps no state, so every
/// wording can be tested.
enum ApproachPresentation {
    /// Of the row in a category, the entry in the menu of a game, and the page.
    static let title = "How to approach it"

    /// Where to read how to approach a subcategory. `nil` when the app has nothing to say about it. A single lesson
    /// opens at once, unless there is a sentence to read before it.
    ///
    /// - Parameter position: The position of the game that asks, if one does.
    static func route(
        to id: SubcategoryId, from position: PositionId? = nil, in catalog: ApproachCatalog
    ) -> Route? {
        guard let approach = catalog.approach(to: id) else { return nil }
        if case .classicLessons(let classic) = onEnum(of: approach), classic.links.note == nil,
           classic.links.lessons.count == 1 {
            return .lesson(classic.links.lessons[0].id)
        }
        return .approach(id, from: position)
    }

    // MARK: The row in a category

    /// `nil` when the app has nothing to say.
    static func row(for id: SubcategoryId, in graph: any AppGraph) -> ApproachRowSummary? {
        graph.approachCatalog.approach(to: id).map {
            ApproachRowSummary(subcategory: graph.positionCatalog.subcategory(at: id).name, detail: detail(of: $0))
        }
    }

    private static func detail(of approach: Approach) -> String {
        switch onEnum(of: approach) {
        case .shortLesson(let lesson):
            return isChecklist(lesson) ? "Three questions to ask" : "Goal, plan and typical mistake"
        case .classicLessons(let classic):
            let lessons = classic.links.lessons
            return lessons.count == 1 ? "Lesson: \(lessons[0].name)" : "\(lessons.count) lessons"
        }
    }

    static func spoken(_ row: ApproachRowSummary) -> String { "How to approach \(row.subcategory). \(row.detail)" }

    // MARK: The page

    /// Under the board before the first step.
    static func introduction(to example: ApproachExample) -> String {
        "Example: \(PracticePresentation.goal(example.goal, player: example.start.sideToMove))"
    }

    static func text(
        of lesson: Approach.ShortLesson, line: LessonLineState, open: Set<Int>, progress: PlayerProgress
    ) -> ApproachText {
        ApproachText(
            line: line,
            // The first sentence of a checklist is no goal.
            goalStart: isChecklist(lesson) ? "" : "Goal. ",
            goal: lesson.goal,
            steps: lesson.steps.enumerated().map { index, step in
                ApproachStepSummary(
                    id: index, question: step.question, text: step.text,
                    lessons: step.lessons.map { LessonPresentation.summary(of: $0, progress: progress) },
                    isOpen: open.contains(index)
                )
            },
            mistake: LessonPresentation.mistake(lesson.mistake),
            aiNote: LessonPresentation.aiNote
        )
    }

    static func links(_ links: LessonLinks, progress: PlayerProgress) -> ClassicLessonsSummary {
        ClassicLessonsSummary(
            title: links.lessons.count == 1 ? "Classic lesson" : "Classic lessons",
            note: links.note,
            lessons: links.lessons.map { LessonPresentation.summary(of: $0, progress: progress) }
        )
    }

    static func spoken(_ step: ApproachStepSummary) -> String {
        ["\(step.id + 1).", step.question, step.text].compactMap(\.self).joined(separator: " ")
    }

    /// Of the row that opens to show the lessons.
    static func title(of lessons: [LessonSummary]) -> String {
        "\(lessons.count) classic \(lessons.count == 1 ? "lesson" : "lessons")"
    }

    static func names(of lessons: [LessonSummary]) -> String { lessons.map(\.name).joined(separator: ", ") }

    static func title(of step: ApproachMainStep) -> String {
        switch step {
        case .play(let position): "Play position \(position.index + 1)"
        case .goBack(let position): "Back to position \(position.index + 1)"
        }
    }

    private static func isChecklist(_ lesson: Approach.ShortLesson) -> Bool {
        lesson.steps.contains { $0.question != nil }
    }
}
