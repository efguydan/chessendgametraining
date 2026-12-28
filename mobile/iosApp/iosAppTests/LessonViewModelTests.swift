@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct LessonViewModelTests {
    private let engine = ScriptedEngine()
    private let feedback = RecordingFeedback()

    private func services(solving solved: [String: [Int]] = [:]) throws -> AppServices {
        try .forTesting(engine: engine, feedback: feedback, solving: solved)
    }

    /// Every position of every lesson, for the player who has finished all of them.
    private func everything(but missing: [String: [Int]] = [:]) throws -> [String: [Int]] {
        try services().graph.lessonCatalog.lessons.reduce(into: [:]) { solved, lesson in
            solved[lesson.id] = lesson.positions.indices.filter { missing[lesson.id]?.contains($0) != true }
        }
    }

    // MARK: Lists

    @Test func theListAndHomeCountWhatIsFinished() throws {
        let services = try services(solving: ["opposition": [0, 1, 2, 3], "lucena": [0]])
        let list = LessonListViewModel(services: services)
        #expect(list.state.groups.map(\.name)
            == ["Pawn endings", "Rook endings", "Queen endings", "Bishops and knights"])
        #expect(list.state.groups.flatMap(\.lessons).count == 26)
        #expect(list.state.groups[0].lessons[1].fraction == 1)
        #expect(list.state.groups[1].lessons[0].solved == 1)
        #expect(list.state.groups[1].lessons[0].total == 5)
        #expect(HomeViewModel(services: services).state.lessons == LessonsSummary(finished: 1, total: 26))
    }

    @Test func aLessonTakesThePlaceOfTheOneBefore() {
        let position = Route.practice(.lesson(LessonPositionId(lesson: "lucena", index: 4)))
        #expect([Route]().opening(.lessons) == [.lessons])
        #expect([Route.lessons].opening(.lesson("lucena")) == [.lessons, .lesson("lucena")])
        #expect([Route.lessons, .lesson("lucena")].opening(position) == [.lessons, .lesson("lucena"), position])
        #expect([Route.lessons, .lesson("lucena"), position].opening(.lesson("philidor"))
            == [.lessons, .lesson("philidor")])
        #expect([Route.lessons, .lesson("lucena"), position].opening(.lessons) == [.lessons])
    }

    // MARK: The main line

    @Test func steppingShowsAndTellsEachMove() throws {
        let model = LessonViewModel(services: try services(), lesson: "lucena")
        let rook = try #require(model.state.line.board.sprites.first { $0.square == Square("d1") })
        #expect(model.state.line.strip.map(\.san).prefix(4) == ["Rd4", "Ra1", "Kc7", "Rc1+"])
        #expect(model.state.line.strip.allSatisfy { !$0.isPlayed })
        #expect(!model.state.line.canStepBack && model.state.line.canStepForward)
        #expect(model.state.line.note == model.state.line.notes[0])

        model.send(.step(.forward))
        #expect(model.state.line.currentMove == model.state.line.strip[0].id)
        #expect(model.state.line.strip.map(\.isPlayed).prefix(2) == [true, false])
        #expect(model.state.line.board.lastMove == Move(from: Square("d1"), to: Square("d4"), promotion: nil))
        #expect(model.state.line.board.sprites.first { $0.id == rook.id }?.square == Square("d4"))
        #expect(model.state.line.note == model.state.line.notes[1])
        #expect(feedback.cues == [.pickUp])
        #expect(feedback.announcements == [model.state.line.notes[1].spoken])

        model.send(.step(.to(model.state.line.strip[10].id)))
        #expect(!model.state.line.canStepForward)
        model.send(.step(.forward))
        #expect(feedback.cues.count == 2)

        model.send(.step(.to(model.state.line.strip[0].id)))
        model.send(.step(.back))
        #expect(model.state.line.currentMove == nil)
        #expect(model.state.line.board.lastMove == nil)
        #expect(feedback.announcements.last == model.state.line.notes[0].text)
    }

    @Test func everyStepHasItsOwnMarksInBothDirections() throws {
        let services = try services()
        for lesson in services.graph.lessonCatalog.lessons {
            let marks = [lesson.startMarks] + lesson.line.map(\.marks)
            let model = LessonViewModel(services: services, lesson: lesson.id)
            #expect(model.state.line.board.lessonMarks == marks[0])
            for step in marks.indices.dropFirst() {
                model.send(.step(.forward))
                #expect(model.state.line.board.lessonMarks == marks[step])
            }
            for step in marks.indices.dropLast().reversed() {
                model.send(.step(.back))
                #expect(model.state.line.board.lessonMarks == marks[step])
            }
        }
        // They are part of the board, and not announced.
        #expect(!feedback.announcements.contains { $0.contains("The square of the pawn:") })
    }

    @Test func practiceShowsNoMarks() async throws {
        try await practise("square-of-the-pawn") { model, _ in
            #expect(model.state.board.lessonMarks == nil)
            engine.replies = ["a5a4"]
            model.send(.board(.drop(from: Square("f6"), to: Square("e5"))))
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            #expect(model.state.board.lessonMarks == nil)
        }
    }

    @Test func blackSeesTheBoardFromBlacksSide() throws {
        #expect(LessonViewModel(services: try services(), lesson: "philidor").state.line.board.isFlipped)
    }

    // MARK: What to do next

    @Test func theMainButtonLeadsToWhatIsLeft() throws {
        func main(_ solved: [String: [Int]]) throws -> (title: String, route: Route?) {
            let model = LessonViewModel(services: try services(solving: solved), lesson: "lucena")
            return (LessonPresentation.title(of: model.state.main), model.route(for: .main))
        }
        func position(_ index: Int32) -> Route { .practice(.lesson(LessonPositionId(lesson: "lucena", index: index))) }

        #expect(try main([:]) == ("Play position 1", position(0)))
        #expect(try main(["lucena": [0, 2]]) == ("Play position 2", position(1)))
        #expect(try main(["lucena": [0, 1, 2, 3, 4], "philidor": [0, 1, 2, 3]])
            == ("Next lesson", .lesson("back-rank-defence")))
        #expect(try main(everything()) == ("Play position 1", position(0)))
    }

    // MARK: Practice

    /// The first position of "The rook's pawn draw", whose main line ends in stalemate.
    private func practise(
        _ lesson: String = "rook-pawn-draw", _ index: Int32 = 0, solving solved: [String: [Int]] = [:],
        hintRest: Duration = .zero,
        _ body: (PracticeViewModel, AppServices) async throws -> Void
    ) async throws {
        let services = try services(solving: solved)
        let start = PracticeStart.lesson(LessonPositionId(lesson: lesson, index: index))
        let model = try PracticeViewModel(
            services: services, start: start, resultDelay: .zero, hintRest: hintRest, copy: { _ in }
        )
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await body(model, services)
    }

    /// Draws by playing the main line of the lesson.
    private func draw(in model: PracticeViewModel, _ services: AppServices) async throws -> PracticeResult {
        let line = services.graph.lessonCatalog["rook-pawn-draw"].line.map(\.played.move)
        engine.replies = line.indices.filter { !$0.isMultiple(of: 2) }.map { line[$0].uci }
        for index in line.indices where index.isMultiple(of: 2) {
            model.send(.board(.drop(from: line[index].from, to: line[index].to)))
            try await eventually("the reply arrives") { model.state.strip.count == index + 2 }
        }
        try await eventually("the result shows") { model.state.result != nil }
        return try #require(model.state.result)
    }

    @Test func aPositionSaysWhereItIsAndIsNothingToContinue() async throws {
        try await practise("lucena", 1) { model, services in
            #expect(model.state.title == "The Lucena position")
            #expect(model.state.subtitle == "Position 2 of 5")
            #expect(model.state.progress.text == "A bishop's pawn, not solved yet")
            #expect(model.state.isInLesson)
            model.send(.nextPosition)
            #expect(model.state.subtitle == "Position 3 of 5")
            model.send(.previousPosition)
            model.send(.previousPosition)
            #expect(!model.state.hasPrevious && model.state.hasNext)
            // Lets the observation begin, which remembers positions from the catalogue.
            await Task.yield()
            #expect(services.lastPositions.latest == nil)
        }
    }

    @Test func theFirstHintIsTheLessonsSentence() async throws {
        let sentence = "The same plan works on another file."
        try await practise("lucena", 1) { model, _ in
            #expect(model.state.hintTitle == "Hint")
            model.send(.hint)
            #expect(model.state.status == PracticeStatus(title: sentence))
            #expect(model.state.hintTitle == "Show move")
            #expect(feedback.announcements == [sentence])
            #expect(!model.state.canRestart)
            #expect(engine.searches.isEmpty)

            engine.replies = ["e1e4"]
            model.send(.hint)
            #expect(model.state.activity == .findingHint)
            try await eventually("the move arrives") { model.state.board.hint != nil }
            #expect(model.state.status.title == "Try Re4")
            #expect(model.state.hintTitle == "Hint")

            // A new attempt starts with the sentence again.
            model.send(.restart)
            #expect(model.state.status.title == "Your move")
            #expect(model.state.hintTitle == "Hint")
            model.send(.hint)
            #expect(model.state.status.title == sentence)

            // So does another position.
            model.send(.nextPosition)
            #expect(model.state.hintTitle == "Hint")
        }
    }

    @Test func aDoubleTapOnHintShowsOnlyTheSentence() async throws {
        try await practise("lucena", 1, hintRest: .seconds(600)) { model, _ in
            model.send(.hint)
            model.send(.hint)
            #expect(model.state.status.title == "The same plan works on another file.")
            #expect(model.state.activity == .idle)
            #expect(!model.state.canRestart)
            #expect(engine.searches.isEmpty)
        }
    }

    @Test func theStatusFollowsWhatWasAskedForLast() async throws {
        let sentence = "The same plan works on another file."
        try await practise("lucena", 1) { model, _ in
            model.send(.hint)
            model.send(.setManual(true))
            #expect(model.state.status.detail == "You are moving both sides")
            #expect(model.state.hintTitle == "Show move")
            model.send(.setManual(false))
            #expect(model.state.status.title == sentence)

            model.send(.restart)
            model.send(.setManual(true))
            model.send(.hint)
            #expect(model.state.status.title == sentence)
        }
    }

    @Test func afterTheFirstMoveAHintIsAMove() async throws {
        try await practise("lucena", 1) { model, _ in
            engine.replies = ["f7g7"]
            model.send(.board(.drop(from: Square("e1"), to: Square("e4"))))
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            model.send(.hint)
            #expect(model.state.activity == .findingHint)
        }
    }

    @Test func onlyRestartBringsTheSentenceBack() async throws {
        let sentence = "The same plan works on another file."
        /// Returns to the start after a move and a reply.
        func goBack(_ isRemoving: Bool, _ model: PracticeViewModel) async throws {
            engine.replies = ["f7g7"]
            model.send(.board(.drop(from: Square("e1"), to: Square("e4"))))
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            if isRemoving {
                model.send(.removeMove(model.state.strip[0].id))
                #expect(model.state.strip.isEmpty)
            } else {
                model.send(.step(.back))
                model.send(.step(.back))
            }
            #expect(model.state.currentMove == nil)
        }
        for isRemoving in [false, true] {
            for hasReadSentence in [false, true] {
                try await practise("lucena", 1) { model, _ in
                    if hasReadSentence { model.send(.hint) }
                    try await goBack(isRemoving, model)
                    #expect(model.state.status.title == "Your move")
                    #expect(model.state.hintTitle == "Hint")
                    model.send(.hint)
                    #expect(model.state.activity == .findingHint)
                    model.send(.stop)

                    #expect(model.state.canRestart)
                    model.send(.restart)
                    #expect(!model.state.canRestart)
                    model.send(.hint)
                    #expect(model.state.status.title == sentence)
                }
            }
        }
    }

    @Test func holdingADrawByRepetitionSolvesThePosition() async throws {
        try await practise { model, services in
            engine.replies = ["b6b7", "b7b6", "b6b7", "b7b6"]
            for (index, move) in [("d7", "d8"), ("d8", "d7"), ("d7", "d8"), ("d8", "d7")].enumerated() {
                #expect(model.state.result == nil)
                model.send(.board(.drop(from: Square(move.0), to: Square(move.1))))
                try await eventually("the reply arrives") { model.state.strip.count == 2 * index + 2 }
            }
            try await eventually("the result shows") { model.state.result != nil }
            let result = try #require(model.state.result)
            #expect(result.title == "Draw" && result.isSuccess)
            #expect(result.message == "The same position came up three times")
            #expect(result.lessonStep == .position(LessonPositionId(lesson: "rook-pawn-draw", index: 1)))
            let lesson = services.graph.lessonCatalog["rook-pawn-draw"]
            #expect(services.graph.progressRepository.progress.value.solvedCount(in: lesson) == 1)
            #expect(feedback.cues.last == .solved)
        }
    }

    @Test func theSentenceIsNoHelpAndTheNextPositionFollows() async throws {
        try await practise { model, services in
            model.send(.hint)
            let result = try await draw(in: model, services)
            #expect(result.title == "Draw")
            #expect(result.message == "Black has no legal move")
            #expect(result.lessonStep == .position(LessonPositionId(lesson: "rook-pawn-draw", index: 1)))
            #expect(model.state.progress.text == "Reach the corner, solved")

            model.send(.openLessonPosition(LessonPositionId(lesson: "rook-pawn-draw", index: 1)))
            #expect(model.state.subtitle == "Position 2 of 4")
            #expect(model.state.result == nil)
        }
    }

    @Test func theLastPositionFinishesTheLesson() async throws {
        try await practise(solving: ["rook-pawn-draw": [1, 2, 3]]) { model, services in
            let result = try await draw(in: model, services)
            #expect(result.title == "Lesson finished")
            #expect(result.message == "Stalemate. 4 of 4 solved")
            #expect(result.brief == "Up next: The distant opposition")
            guard case .nextLesson(let next) = result.lessonStep else {
                Issue.record("No next lesson: \(result)")
                return
            }
            #expect(next.name == "The distant opposition")
            #expect(model.route(for: .openLesson(next.id)) == .lesson("distant-opposition"))

            // The main button still leads there when the player has looked through the moves.
            model.send(.reviewMoves)
            #expect(model.state.wayOn == nil)
            while model.state.canStepForward { model.send(.step(.forward)) }
            #expect(model.state.wayOn == .nextLesson(next.id))

            // The lesson was finished before this attempt, so its positions follow in order.
            model.send(.tryAgain)
            #expect(try await draw(in: model, services).lessonStep
                == .position(LessonPositionId(lesson: "rook-pawn-draw", index: 1)))
        }
    }

    @Test func withHelpTheOnlyPositionLeftComesAgain() async throws {
        try await practise(solving: ["rook-pawn-draw": [1, 2, 3]]) { model, services in
            model.send(.hint)
            engine.replies = [services.graph.lessonCatalog["rook-pawn-draw"].line[0].played.move.uci]
            model.send(.hint)
            try await eventually("the move arrives") { model.state.board.hint != nil }
            let result = try await draw(in: model, services)
            #expect(result.lessonStep == .samePosition)
            #expect(result.message
                == "Black has no legal move. You had help, so this one does not count. It is the only one left")
            #expect(result.brief == "You had help, and only this one is left")
        }
    }

    @Test func theLastLessonEndsThemAll() async throws {
        try await practise(solving: everything(but: ["rook-pawn-draw": [0]])) { model, services in
            let result = try await draw(in: model, services)
            #expect(result.title == "All lessons finished")
            #expect(result.message == "Stalemate. You have solved all 26 lessons")
            #expect(result.brief == "You have solved all 26 lessons")
            #expect(result.lessonStep == .allFinished)
            #expect(model.route(for: .openLessons) == .lessons)
        }
    }
}
