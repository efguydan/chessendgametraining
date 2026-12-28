@preconcurrency import EndgameCore

/// Puts the lessons and the player's progress in them into words. It keeps no state, so every wording can be tested.
enum LessonPresentation {
    /// What the lessons are about.
    static let subject = "Classic endgames"

    // MARK: All lessons

    static func summary(of catalog: LessonCatalog, progress: PlayerProgress) -> LessonsSummary {
        LessonsSummary(finished: Int(progress.finishedCount(in: catalog)), total: catalog.lessons.count)
    }

    static func spoken(_ lessons: LessonsSummary) -> String {
        "Lessons, \(subject.lowercased()), \(lessons.finished) of \(lessons.total) finished"
    }

    static func groups(of catalog: LessonCatalog, progress: PlayerProgress) -> [LessonGroupSummary] {
        catalog.groups.map { group in
            LessonGroupSummary(
                id: group.id, name: group.name, lessons: group.lessons.map { summary(of: $0, progress: progress) }
            )
        }
    }

    static func summary(of lesson: Lesson, progress: PlayerProgress) -> LessonSummary {
        LessonSummary(
            id: lesson.id, name: lesson.name, idea: lesson.idea, board: board(of: lesson),
            solved: Int(progress.solvedCount(in: lesson)), total: lesson.positions.count
        )
    }

    static func spoken(_ lesson: LessonSummary) -> String {
        let progress = lesson.solved == lesson.total
            ? "Finished" : BrowsePresentation.solved(lesson.solved, of: lesson.total)
        return "\(lesson.name). \(lesson.idea) \(progress)"
    }

    /// The first position, from the side of the player.
    private static func board(of lesson: Lesson) -> BoardContent {
        BoardContent(still: lesson.start, isFlipped: lesson.start.sideToMove == .black)
    }

    // MARK: One lesson

    /// What to say at the start and after each move of a line.
    static func notes(on line: [LessonStep], introduction: String) -> [LessonNote] {
        [LessonNote(text: introduction, spoken: introduction, isAboutTheMove: false)] + line.map { step in
            let move = "\(step.played.side.name): \(step.played.spoken)"
            guard let note = step.note else { return LessonNote(text: move, spoken: move, isAboutTheMove: true) }
            return LessonNote(text: note, spoken: "\(move). \(note)", isAboutTheMove: false)
        }
    }

    /// The position, and what is drawn on it to explain the step.
    static func spoken(_ board: BoardContent) -> String {
        ["Chess board.", board.position.spokenPosition, board.lessonMarks?.spoken].compactMap(\.self)
            .joined(separator: " ")
    }

    static func otherNames(of lesson: Lesson) -> String? {
        lesson.otherNames.isEmpty ? nil : "Also called: \(lesson.otherNames.joined(separator: ", "))"
    }

    /// Splits off the words that say what the text is about, to set them apart.
    static func mistake(_ text: String) -> LessonMistake {
        let start = ["The typical mistakes", "The typical mistake"].first { text.hasPrefix($0) } ?? ""
        return LessonMistake(start: start, rest: String(text.dropFirst(start.count)))
    }

    /// CI keeps this true, with `mobile/content/check/check.py`. It says "by computer" and not "with a
    /// tablebase", because two positions have more pieces than the Lichess tablebase covers.
    static let aiNote = "Written with AI. The moves are checked by computer, but the explanations may be wrong."
    static let reportMistake = "Report a mistake"

    static func positions(of lesson: Lesson, progress: PlayerProgress) -> [LessonPositionSummary] {
        lesson.positions.enumerated().map { index, position in
            // Every position of a lesson is legal, which the shared code checks when it reads them.
            guard let board = try? Board(fen: position.endgame.fen) else { fatalError("Not a position: \(position)") }
            return LessonPositionSummary(
                id: index,
                title: position.title,
                goal: "\(board.sideToMove.name) to \(position.endgame.goal == .checkmate ? "win" : "draw")",
                isSolved: progress.attempt(at: position.endgame.fen) is Attempt.Solved
            )
        }
    }

    static func spoken(_ position: LessonPositionSummary) -> String {
        "Position \(position.id + 1), \(position.title), \(position.goal), "
            + (position.isSolved ? "solved" : "not solved yet")
    }

    static func title(of step: LessonMainStep) -> String {
        switch step {
        case .position(let index): "Play position \(index + 1)"
        case .nextLesson: "Next lesson"
        }
    }

    // MARK: Result

    /// Adds to the result of a position where its lesson goes on.
    static func result(
        _ result: PracticeResult, of outcome: PracticeOutcome, in lesson: Lesson, next: NextInLesson,
        lessons: LessonCatalog
    ) -> PracticeResult {
        var result = result
        switch onEnum(of: next) {
        case .position(let next):
            result.lessonStep = .position(next.id)
        case .samePosition:
            result.lessonStep = .samePosition
            result.message += ". It is the only one left"
            result.brief = "You had help, and only this one is left"
        case .lessonFinished(let finished):
            result.lessonStep = finished.nextLesson.map { next in
                .nextLesson(NextLesson(id: next.id, name: next.name, board: board(of: next)))
            } ?? .allFinished
            // The lesson was finished before, and this attempt does not count.
            guard !outcome.isAssisted else { break }
            let ending = outcome.end == .checkmate
                ? "Checkmate in \(PracticePresentation.moves(PracticePresentation.fullMoves(outcome.halfMoves)))"
                : PracticePresentation.name(of: outcome.end)
            result.comparison = nil
            if let next = finished.nextLesson {
                let count = lesson.positions.count
                result.title = "Lesson finished"
                result.message = "\(ending). \(BrowsePresentation.solved(count, of: count))"
                result.brief = "Up next: \(next.name)"
            } else {
                result.title = "All lessons finished"
                result.message = "\(ending). You have solved all \(lessons.lessons.count) lessons"
                result.brief = "You have solved all \(lessons.lessons.count) lessons"
            }
        }
        return result
    }
}

extension LessonCatalog {
    /// A lesson whose id comes from this catalogue.
    subscript(id: String) -> Lesson {
        guard let lesson = lesson(id: id) else { fatalError("No lesson \(id)") }
        return lesson
    }
}
