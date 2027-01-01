@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

struct PracticeViewModelTests {
    private let engine = ScriptedEngine()
    private let feedback = RecordingFeedback()

    /// King and queen against king, from the catalogue. White mates in 8.
    private static let queenEnding = PracticeStart.position(PositionId(category: 0, subcategory: 0, index: 0))
    /// White mates in 2, starting with Nf3.
    private static let twoKnights = PracticeStart.position(PositionId(category: 3, subcategory: 2, index: 4))

    /// A view model that is being observed until `body` returns.
    private func practise(
        _ start: PracticeStart, movesToMate: Bool = false, copy: @escaping (String) -> Void = { _ in },
        _ body: (PracticeViewModel, AppServices) async throws -> Void
    ) async throws {
        let services = try AppServices.forTesting(engine: engine, feedback: feedback, movesToMate: movesToMate)
        let model = try PracticeViewModel(services: services, start: start, resultDelay: .zero, copy: copy)
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await body(model, services)
    }

    private func play(_ from: String, _ to: String, in model: PracticeViewModel) {
        model.send(.board(.tap(Square(from))))
        model.send(.board(.tap(Square(to))))
    }

    @Test func tappingAPieceAndASquarePlaysAndShowsTheReply() async throws {
        engine.replies = ["d7e6"]
        try await practise(Self.queenEnding) { model, _ in
            #expect(model.state.title == "Queen")
            #expect(model.state.subtitle == "Position 1 of 14")
            #expect(model.state.goal == "White to play and win")
            #expect(model.state.progress == PracticeProgress(result: "Not solved yet"))
            #expect(model.state.status.title == "Your move")

            model.send(.board(.tap(Square("c1"))))
            #expect(model.state.board.selected == Square("c1"))
            #expect(model.state.board.destinations.contains(Square("c7")) == false)
            #expect(model.state.board.destinations.contains(Square("h6")))

            model.send(.board(.tap(Square("g5"))))
            #expect(model.state.board.selected == nil)
            #expect(model.state.status.title == "Black is thinking")

            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            #expect(model.state.strip.map(\.san) == ["Qg5", "Ke6"])
            #expect(model.state.strip.map(\.number) == ["1.", nil])
            #expect(model.state.status.title == "Your move")
            #expect(model.state.losesMovesOnRestart)
            try await eventually("the reply is spoken") { feedback.announcements.contains("Black: king to e6") }
        }
    }

    @Test(arguments: [true, false])
    func aStartWithEnPassantShowsTheStepBeforeIt(isPuzzle: Bool) async throws {
        let fen = "8/8/p6p/PpkP3P/2Pp4/8/2K5/8 w - b6 0 1"
        let words = "Black has just played b7-b5", step = Move(from: Square("b7"), to: Square("b5"), promotion: nil)
        engine.replies = ["c5b6"]
        let start = isPuzzle ? PracticeStart.matePuzzle(fen: fen, mateIn: 9) : .custom(fen: fen, goal: .checkmate)
        try await practise(start) { model, _ in
            @MainActor func expectTheStart() {
                #expect(model.state.board.lastMove == step)
                #expect(model.state.status.title == words)
                #expect(model.state.board.spoken.hasSuffix("pawn h6. Black has just played b7 to b5"))
                #expect(model.state.currentMove == nil)
                #expect(!model.state.canStepBack)
            }
            expectTheStart()
            #expect(model.state.strip.isEmpty)

            play("a5", "b6", in: model)
            #expect(model.state.board.spokenStepBefore == nil)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            #expect(model.state.strip.map(\.san) == ["axb6", "Kxb6"])
            #expect(model.state.status.title == "Your move")
            #expect(!model.state.board.spoken.contains("just played"))

            model.send(.step(.back))
            model.send(.step(.back))
            expectTheStart()
            #expect(model.state.strip.count == 2)

            model.send(.restart)
            #expect(model.state.board.lastMove == step)
            engine.replies = ["a5b6"]
            model.send(.hint)
            try await eventually("the hint arrives") { model.state.board.hint != nil }
            #expect(model.state.status.title == "Try axb6")
            #expect(model.state.board.lastMove == step)
        }
    }

    @Test func onlyTheCatalogueSaysWhoComposedAPosition() async throws {
        // King and pawns, by L. Prokeš.
        try await practise(.position(PositionId(category: 1, subcategory: 1, index: 6))) { model, services in
            #expect(model.state.progress.text == "L. Prokeš, 1946. Not solved yet")
            #expect(model.state.progress.spoken == "Composed by L. Prokeš in 1946. Not solved yet")

            // The same position in a lesson and in the catalogue.
            let id = LessonPositionId(lesson: "reti-manoeuvre", index: 0)
            let fen = services.graph.lessonCatalog.position(at: id).endgame.fen
            let games = services.graph.positionCatalog.categories.flatMap(\.subcategories).flatMap(\.games)
            #expect(games.first { $0.fen == fen }?.composer == Composer(name: "R. Réti", year: 1921))
            model.send(.openLessonPosition(id))
            #expect(model.state.progress == PracticeProgress(result: "Réti's position, not solved yet"))
        }
    }

    @Test func aDropWhereThePieceCannotGoChangesNothing() async throws {
        try await practise(Self.queenEnding) { model, _ in
            let before = model.state.board.position
            model.send(.board(.drop(from: Square("c1"), to: Square("b3"))))
            model.send(.board(.drop(from: Square("c1"), to: nil)))
            #expect(model.state.board.position == before)
            #expect(engine.searches.isEmpty)

            model.send(.board(.drop(from: Square("c1"), to: Square("g5"))))
            #expect(model.state.strip.map(\.san) == ["Qg5"])
        }
    }

    @Test func aPawnAsksWhatToBecomeAndTheEasyWinIsOffered() async throws {
        engine.replies = ["a2b3"]
        try await practise(.custom(fen: "8/7P/8/8/8/8/k7/2K5 w - - 0 1", goal: .checkmate)) { model, services in
            play("h7", "h8", in: model)
            #expect(model.state.board.promotion?.choices == [.queen, .rook, .bishop, .knight])
            #expect(model.state.strip.isEmpty)

            model.send(.board(.cancelPromotion))
            #expect(model.state.board.promotion == nil)

            play("h7", "h8", in: model)
            model.send(.board(.promote(.queen)))
            #expect(model.state.strip.map(\.san) == ["h8=Q"])
            #expect(model.state.isAskingToFinish)
            #expect(!model.state.canStepBack)
            try await eventually("the question is spoken") { !feedback.announcements.isEmpty }

            model.send(.answerFinish(accepted: false, remember: true))
            #expect(!model.state.isAskingToFinish)
            #expect(services.graph.settingsRepository.settings.value.practice.trivialPositions == .playOn)
            try await eventually("the reply is spoken") { feedback.announcements.last == "Black: king to b3" }
            #expect(feedback.announcements.dropLast() == ["Finish this win for you?"], "only once")
        }
    }

    @Test func theQuestionIsSpokenAfterTheReply() async throws {
        try await practise(.custom(fen: "7k/8/5K2/8/8/8/6p1/6Q1 w - - 0 1", goal: .checkmate)) { model, services in
            let repository = services.graph.settingsRepository
            repository.setPractice(repository.settings.value.practice.with(trivialPositions: .playOn))
            play("g1", "g2", in: model)
            try await eventually("the opponent thinks") { engine.searches.count == 1 }
            repository.setPractice(repository.settings.value.practice.with(trivialPositions: .ask))
            engine.searches[0].completion.found(move: "h8h7")
            try await eventually("both are spoken") { feedback.announcements.count == 2 }
            #expect(feedback.announcements == ["Black: king to h7", "Finish this win for you?"])
            #expect(model.state.isAskingToFinish)
        }
    }

    @Test func aHintShowsNotationAndSpeaksWords() async throws {
        engine.replies = ["g1f3"]
        try await practise(Self.twoKnights) { model, _ in
            model.send(.hint)
            #expect(model.state.activity == .findingHint)
            try await eventually("the hint arrives") { model.state.board.hint != nil }
            #expect(model.state.status.title == "Try Nf3")
            #expect(feedback.announcements == ["Try knight to f3"])
        }
    }

    @Test func aWinShowsTheResultAndSavesIt() async throws {
        engine.replies = ["g7g5"]
        try await practise(Self.twoKnights) { model, _ in
            play("g1", "f3", in: model)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            play("e2", "g3", in: model)
            try await eventually("the result shows") { model.state.result != nil }

            #expect(model.state.result == PracticeResult(
                title: "Checkmate", message: "Solved in 2 moves",
                brief: "Solved in 2 moves, as fast as possible", comparison: .init(moves: 2, fastest: 2),
                isSuccess: true
            ))
            #expect(model.state.progress.text == "Solved in 2 moves")
            #expect(feedback.cues.last == .solved)

            model.send(.reviewMoves)
            #expect(model.state.result == nil)
            #expect(model.state.currentMove == nil)
            #expect(model.state.strip.count == 3)

            model.send(.tryAgain)
            #expect(model.state.strip.isEmpty)
        }
    }

    @Test func afterTheResultTheMainButtonLeadsOnWhereTheGameIsOver() async throws {
        engine.replies = ["g7g5"]
        try await practise(Self.twoKnights) { model, _ in
            play("g1", "f3", in: model)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            play("e2", "g3", in: model)
            #expect(model.state.strip.count == 3)
            #expect(model.state.wayOn == nil, "not before the result")
            // Restart would ask its question where the result is about to come.
            #expect(model.state.awaitsChoice)
            try await eventually("the result shows") { model.state.result != nil }
            #expect(model.state.wayOn == nil, "the result has it")
            #expect(model.state.awaitsChoice)

            // The final position stays.
            model.send(.closeResult)
            #expect(model.state.result == nil)
            #expect(model.state.currentMove == model.state.strip.last?.id)
            #expect(model.state.wayOn == .nextPosition)
            #expect(!model.state.awaitsChoice)

            // Back at the start.
            model.send(.reviewMoves)
            #expect(model.state.wayOn == nil)
            #expect(model.state.canUseHint)
            for _ in 1...3 { model.send(.step(.forward)) }
            #expect(model.state.result == nil)
            #expect(model.state.wayOn == .nextPosition)
            model.send(.step(.back))
            #expect(model.state.wayOn == nil)

            model.send(.step(.forward))
            let title = model.state.subtitle
            model.send(WayOn.nextPosition.action)
            #expect(model.state.wayOn == nil)
            #expect(model.state.subtitle != title)
        }
    }

    @Test func everyEndKeepsItsOwnMainButton() async throws {
        try await practise(.custom(fen: "k7/8/1K6/8/8/8/2Q5/8 w - - 0 1", goal: .checkmate)) { model, _ in
            play("c2", "c7", in: model)
            try await eventually("the stalemate shows") { model.state.result?.title == "Stalemate" }
            model.send(.step(.back))
            #expect(model.state.result == nil)
            play("c2", "c8", in: model)
            try await eventually("the mate shows") { model.state.result?.title == "Checkmate" }
            model.send(.reviewMoves)

            let ends = try #require(model.state.strip.first?.alternatives)
            #expect(ends.map(\.san) == ["Qc7", "Qc8#"])
            model.send(.step(.to(ends[0].id)))
            #expect(model.state.wayOn == .tryAgain)
            model.send(.step(.to(ends[1].id)))
            #expect(model.state.wayOn == .randomPosition)

            // The moves of the next attempt can have the same numbers.
            model.send(.tryAgain)
            #expect(model.state.wayOn == nil)
        }
    }

    @Test func otherMovesFromTheSamePositionBecomeAlternatives() async throws {
        engine.replies = ["g7g5", "g7g6"]
        try await practise(Self.twoKnights) { model, _ in
            play("g1", "f3", in: model)
            try await eventually("the first reply arrives") { model.state.strip.count == 2 }
            model.send(.step(.back))
            #expect(model.state.status == PracticeStatus(title: "Black to move", offersReply: true))
            model.send(.step(.back))
            #expect(model.state.canStepForward)

            play("h3", "g3", in: model)
            try await eventually("the second reply arrives") { model.state.strip.count == 2 }
            let first = try #require(model.state.strip.first)
            #expect(first.san == "Kg3")
            #expect(first.alternatives.map(\.san) == ["Nf3", "Kg3"])

            model.send(.step(.to(first.alternatives[0].id)))
            #expect(model.state.strip.map(\.san) == ["Nf3", "g5"])
            #expect(model.state.strip.map(\.isPlayed) == [true, false])

            model.send(.removeMove(first.alternatives[0].id))
            #expect(model.state.strip.map(\.san) == ["Kg3", "g6"])
            #expect(model.state.strip.first?.alternatives == [])
        }
    }

    @Test func onlyTheHintWaitsWhileTheOpponentThinks() async throws {
        try await practise(Self.queenEnding) { model, _ in
            #expect(model.state.canUseSolve && model.state.canUseHint)
            play("c1", "g5", in: model)
            #expect(model.state.activity == .replying)
            #expect(model.state.canStepBack && !model.state.canStepForward)
            #expect(model.state.canUseSolve && !model.state.canUseHint)

            try await eventually("the search starts") { engine.searches.count == 1 }
            engine.searches[0].completion.found(move: "d7e6")
            try await eventually("the reply arrives") { model.state.activity == .idle }
            #expect(model.state.canStepBack)
            #expect(model.state.canUseSolve && model.state.canUseHint)
        }
    }

    @Test func onlyStoppingIsLeftWhileTheAppSolvesOrLooksForAHint() async throws {
        engine.replies = ["d7e6"]
        try await practise(Self.queenEnding) { model, _ in
            play("c1", "g5", in: model)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }

            model.send(.solve)
            #expect(model.state.activity == .solving)
            #expect(!model.state.canStepBack)
            #expect(model.state.canUseSolve && !model.state.canUseHint)
            model.send(.stop)
            #expect(model.state.activity == .idle)
            #expect(model.state.canStepBack)

            model.send(.hint)
            #expect(model.state.activity == .findingHint)
            #expect(!model.state.canStepBack)
            #expect(!model.state.canUseSolve && model.state.canUseHint)
            model.send(.stop)
            #expect(model.state.activity == .idle)
        }
    }

    @Test func onlyMovingBothSidesMovesTheOpponentsPieces() async throws {
        engine.replies = ["d7e6"]
        try await practise(Self.queenEnding) { model, _ in
            play("c1", "g5", in: model)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
            model.send(.step(.back))
            #expect(model.state.status.title == "Black to move")
            #expect(model.state.status.offersReply)
            #expect(model.state.canUseSolve && !model.state.canUseHint)
            play("d7", "c6", in: model)
            #expect(model.state.board.selected == nil)
            #expect(model.state.strip.map(\.san) == ["Qg5", "Ke6"])

            model.send(.setManual(true))
            play("d7", "c6", in: model)
            #expect(model.state.strip.map(\.san) == ["Qg5", "Kc6"])
        }
    }

    @Test func aFailedSearchOffersToAskAgain() async throws {
        engine.fails = true
        try await practise(Self.queenEnding) { model, _ in
            play("c1", "g5", in: model)
            try await eventually("the failure shows") { model.state.status.title == "No move was found" }
            #expect(model.state.status.offersReply)

            engine.fails = false
            engine.replies = ["d7e6"]
            model.send(.requestReply)
            try await eventually("the reply arrives") { model.state.strip.count == 2 }
        }
    }

    @Test func movesToMateShowOnlyWhenWanted() async throws {
        try await practise(Self.queenEnding, movesToMate: true) { model, _ in
            #expect(model.state.progress.text == "Mate in 8, not solved yet")
        }
    }

    @Test func blackSeesTheBoardFromBlacksSide() async throws {
        try await practise(.custom(fen: "8/8/4k3/8/8/5P1K/8/8 b - - 0 1", goal: .draw)) { model, _ in
            #expect(model.state.goal == "Black to play and draw")
            #expect(model.state.board.isFlipped)
            model.send(.flipBoard)
            #expect(!model.state.board.isFlipped)
        }
    }

    @Test func openingAnotherPositionStopsTheSearch() async throws {
        try await practise(Self.queenEnding) { model, _ in
            #expect(!model.state.hasPrevious)
            play("c1", "g5", in: model)
            try await eventually("the search starts") { engine.searches.count == 1 }

            model.send(.nextPosition)
            #expect(model.session == 1)
            #expect(model.state.subtitle == "Position 2 of 14")
            #expect(model.state.strip.isEmpty)
            #expect(model.state.hasPrevious)
            try await eventually("the search stops") { engine.searches[0].handle.isCancelled }
        }
    }

    @Test func leavingStopsTheSearch() async throws {
        weak var left: PracticeViewModel?
        try await practise(Self.queenEnding) { model, _ in
            left = model
            play("c1", "g5", in: model)
            try await eventually("the search starts") { engine.searches.count == 1 }
        }
        try await eventually("the search stops") { engine.searches[0].handle.isCancelled }
        #expect(left == nil)
    }

    @Test func copyingConfirmsInTheStatus() async throws {
        var copied: [String] = []
        try await practise(Self.queenEnding, copy: { copied.append($0) }) { model, _ in
            model.send(.copyPosition)
            #expect(copied == ["8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1"])
            #expect(model.state.status.title == "Position copied")
            #expect(model.state.analysisURL?.absoluteString
                == "https://lichess.org/analysis/standard/8/3k4/8/8/8/8/2K5/2Q5_w_-_-_0_1?color=white")
        }
    }

    @Test func refusesAPositionThatCannotBePlayed() throws {
        let services = try AppServices.forTesting(engine: engine)
        #expect(throws: (any Error).self) {
            try PracticeViewModel(services: services, start: .custom(fen: "8/8/8/8 w", goal: .draw))
        }
    }
}
