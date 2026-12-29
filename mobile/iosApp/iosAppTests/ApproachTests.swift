@testable import Endgames
@preconcurrency import EndgameCore
import SwiftUI
import Testing

/// The page "How to approach it", the ways there and the way back.
struct ApproachTests {
    private let engine = ScriptedEngine()
    private let feedback = RecordingFeedback()

    private static let rookAgainstBishop = SubcategoryId(category: 6, subcategory: 0)
    private static let twoPawnsAgainstPawn = SubcategoryId(category: 1, subcategory: 3)
    private static let knightAgainstPawn = SubcategoryId(category: 3, subcategory: 0)
    private static let rookPawnAgainstRook = SubcategoryId(category: 5, subcategory: 6)

    private func services(
        solving solved: [String: [Int]] = [:], positions: [PositionId] = []
    ) throws -> AppServices {
        try .forTesting(engine: engine, feedback: feedback, solving: solved, positions: positions)
    }

    private func position(_ index: Int, in id: SubcategoryId) -> PositionId {
        PositionId(category: id.category, subcategory: id.subcategory, index: Int32(index))
    }

    private func page(_ id: SubcategoryId, from game: PositionId? = nil, _ services: AppServices) -> ApproachViewModel {
        ApproachViewModel(services: services, subcategory: id, game: game)
    }

    // MARK: The row in a category

    @Test func everySubcategorySaysWhatItHasAndLeadsThere() throws {
        let graph = try services().graph
        var counts: [String: Int] = [:]
        for (category, group) in graph.positionCatalog.categories.enumerated() {
            for (index, subcategory) in group.subcategories.enumerated() {
                let id = SubcategoryId(category: Int32(category), subcategory: Int32(index))
                let row = ApproachPresentation.row(for: id, in: graph)
                #expect(row == nil || row?.subcategory == subcategory.name)
                let leadsTo = switch ApproachPresentation.route(to: id, in: graph.approachCatalog) {
                case nil: "nowhere"
                case .approach(id, from: nil): "page"
                case .lesson: "lesson"
                default: "somewhere else"
                }
                let detail = row?.detail.hasPrefix("Lesson: ") == true ? "Lesson" : row?.detail ?? "nothing"
                counts["\(detail) - \(leadsTo)", default: 0] += 1
            }
        }
        #expect(counts == [
            "Goal, plan and typical mistake - page": 11, "Three questions to ask - page": 8,
            // With and without a sentence to read first.
            "Lesson - page": 6, "Lesson - lesson": 5,
            "3 lessons - page": 1, "6 lessons - page": 1, "nothing - nowhere": 100
        ])
    }

    @Test func theRowFollowsTheOpenSubcategory() throws {
        let model = CategoryViewModel(services: try services(), category: 5)
        #expect(model.state.approach
            == ApproachRowSummary(subcategory: "Rook vs Pawn", detail: "Lesson: Rook against pawn"))
        #expect(model.approach == .lesson("rook-against-pawn"))
        model.send(.toggle(1))
        #expect(model.state.approach?.detail == "Lesson: Rook against pawn")
        #expect(model.approach == .approach(SubcategoryId(category: 5, subcategory: 1)))
        model.send(.toggle(6))
        #expect(model.state.approach.map(ApproachPresentation.spoken) == "How to approach Rook Pawn vs Rook. 6 lessons")
        model.send(.toggle(7))
        #expect(model.state.approach == nil)
        #expect(model.approach == nil)
    }

    // MARK: The page

    @Test func aPlanHasAGoalAndNumberedSteps() throws {
        let state = page(Self.rookAgainstBishop, try services()).state
        let text = try #require(state.text)
        #expect(state.title == "Rook vs Bishop")
        #expect(text.line.note.text == "Example: White to play and win")
        #expect(text.goalStart == "Goal. ")
        #expect(text.steps.map(\.question) == [nil, nil, nil])
        #expect(text.steps.allSatisfy { $0.lessons.isEmpty })
        #expect(ApproachPresentation.spoken(text.steps[1]) == "2. Keep the enemy king there. "
            + "Bring your own a knight's move from the corner, such as g6 for h8.")
        #expect(text.mistake.start == "The typical mistake")
        #expect(text.aiNote == LessonPresentation.aiNote)
        #expect(state.classicLessons == nil)
    }

    @Test func aChecklistHasNoGoal() throws {
        let state = page(Self.twoPawnsAgainstPawn, try services()).state
        let text = try #require(state.text)
        #expect(state.title == "Two Pawns vs Pawn")
        #expect(text.goalStart == "")
        #expect(ApproachPresentation.spoken(text.steps[0]) == "1. Can a pawn run? "
            + "Draw its square, count the moves of both sides, and look for a breakthrough.")
        #expect(text.steps.map { ApproachPresentation.title(of: $0.lessons) }
            == ["2 classic lessons", "4 classic lessons", "5 classic lessons"])
        #expect(ApproachPresentation.names(of: text.steps[0].lessons) == "The square of the pawn, The breakthrough")
    }

    /// The words of the app fit what is in the file.
    @Test func everyShortLessonFitsItsPage() throws {
        let services = try services()
        for (category, group) in services.graph.positionCatalog.categories.enumerated() {
            for index in group.subcategories.indices {
                let id = SubcategoryId(category: Int32(category), subcategory: Int32(index))
                guard case .approach = ApproachPresentation.route(to: id, in: services.graph.approachCatalog),
                      let text = page(id, services).state.text else { continue }
                #expect(text.steps.count == 3, "the row says how many questions there are")
                #expect(!text.mistake.start.isEmpty)
                let questions = text.steps.filter { $0.question != nil }
                #expect(questions.count == (text.goalStart.isEmpty ? 3 : 0))
                #expect(questions.allSatisfy { !$0.lessons.isEmpty })
            }
        }
    }

    @Test func theExampleStepsLikeALesson() throws {
        let services = try services()
        let model = page(Self.rookAgainstBishop, services)
        let approach = services.graph.approachCatalog.approach(to: Self.rookAgainstBishop)
        let lesson = try #require(approach as? Approach.ShortLesson)
        let board = try #require(model.state.text?.line.board)
        #expect(board.lessonMarks == lesson.example.startMarks)
        #expect(LessonPresentation.spoken(board).hasSuffix("A corner of the bishop's colour: h8."))
        for step in lesson.example.line {
            model.send(.step(.forward))
            #expect(model.state.text?.line.board.position == step.played.board)
            #expect(model.state.text?.line.board.lessonMarks == step.marks)
        }
        #expect(model.state.text?.line.canStepForward == false)
        #expect(feedback.cues == lesson.example.line.map { _ in .pickUp })
        #expect(feedback.announcements.first == "White: king to g6. The only winning move.")
    }

    @Test func rowsOpenOneByOneAndStayOpen() async throws {
        let model = page(Self.twoPawnsAgainstPawn, try services())
        func open() -> [Bool]? { model.state.text?.steps.map(\.isOpen) }
        #expect(open() == [false, false, false])
        model.send(.toggle(0))
        model.send(.toggle(2))
        #expect(open() == [true, false, true])
        #expect(model.route(for: .openLesson("breakthrough")) == .lesson("breakthrough"))

        // The screen goes when a lesson covers it, and comes back.
        let observation = Task { await model.observe() }
        await Task.yield()
        observation.cancel()
        #expect(open() == [true, false, true])
        model.send(.toggle(0))
        #expect(open() == [false, false, true])
    }

    @Test func classicLessonsShowTheirProgress() throws {
        let services = try services(solving: ["lucena": [0], "knight-against-rook-pawn": [0, 1, 2, 3]])
        let links = try #require(page(Self.rookPawnAgainstRook, services).state.classicLessons)
        #expect(links.title == "Classic lessons")
        #expect(links.note?.hasPrefix("To win, start with the first two.") == true)
        #expect(links.lessons.map(\.name).prefix(2) == ["Cutting off the king", "The Lucena position"])
        #expect(links.lessons.map(\.solved) == [0, 1, 0, 0, 0, 0])
        #expect(page(Self.rookPawnAgainstRook, services).state.text == nil)

        // After the text of a short lesson.
        let state = page(Self.knightAgainstPawn, services).state
        #expect(state.text != nil)
        #expect(state.classicLessons?.title == "Classic lesson")
        #expect(state.classicLessons?.lessons.map(\.id) == ["knight-against-rook-pawn"])
    }

    // MARK: The main button

    @Test func theMainButtonPlaysTheFirstUnsolvedPosition() throws {
        func main(_ solved: [Int]) throws -> (title: String, route: Route?) {
            let id = Self.rookAgainstBishop
            let model = page(id, try services(positions: solved.map { position($0, in: id) }))
            return (ApproachPresentation.title(of: model.state.main), model.route(for: .main))
        }
        func route(_ index: Int) -> Route { .practice(.position(position(index, in: Self.rookAgainstBishop))) }
        #expect(try main([]) == ("Play position 1", route(0)))
        #expect(try main([0, 1, 2, 3, 4, 7]) == ("Play position 6", route(5)))
        #expect(try main(Array(0..<63)) == ("Play position 1", route(0)))
    }

    @Test func fromAGameTheMainButtonLeadsBack() throws {
        let game = position(5, in: Self.rookAgainstBishop)
        let model = page(Self.rookAgainstBishop, from: game, try services())
        #expect(ApproachPresentation.title(of: model.state.main) == "Back to position 6")
        #expect(model.route(for: .main) == nil)
    }

    // MARK: The way back

    @Test func aLessonTakesThePlaceOfAnotherButNotOfAGame() {
        let page = Route.approach(Self.rookPawnAgainstRook)
        let game = Route.practice(.position(position(5, in: Self.rookPawnAgainstRook)))
        let pageAboveGame = Route.approach(Self.rookPawnAgainstRook, from: position(5, in: Self.rookPawnAgainstRook))
        let lucena = Route.lesson("lucena"), philidor = Route.lesson("philidor")
        let lessonPosition = Route.practice(.lesson(LessonPositionId(lesson: "lucena", index: 4)))
        for below in [[.category(5)], [.category(5), page], [.category(5), game], [.category(5), game, pageAboveGame]] {
            #expect(below.opening(lucena) == below + [lucena])
            #expect((below + [lucena]).opening(lessonPosition) == below + [lucena, lessonPosition])
            // The next lesson, and the list after the last one.
            #expect((below + [lucena, lessonPosition]).opening(philidor) == below + [philidor])
            #expect((below + [lucena, lessonPosition]).opening(.lessons) == below + [.lessons])
            #expect((below + [.lessons, lucena, lessonPosition]).opening(philidor) == below + [.lessons, philidor])
            #expect((below + [.lessons, lucena, lessonPosition]).opening(.lessons) == below + [.lessons])
        }
        #expect([.category(5), game].opening(pageAboveGame) == [.category(5), game, pageAboveGame])
        #expect([.category(5), page].opening(game) == [.category(5), page, game])
    }

    // MARK: From a game

    private func practise(
        _ start: PracticeStart, _ services: AppServices, _ body: (PracticeViewModel) async throws -> Void
    ) async throws {
        try await body(PracticeViewModel(services: services, start: start, resultDelay: .zero, copy: { _ in }))
    }

    /// Runs `body` while the screen shows the game.
    private func showing(_ model: PracticeViewModel, _ body: () async throws -> Void) async throws {
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await body()
    }

    @Test func theMenuLeadsWhereTheRowLeads() async throws {
        let services = try services()
        func approach(_ start: PracticeStart) throws -> Route? {
            let model = try PracticeViewModel(services: services, start: start)
            let route = model.route(for: .openApproach)
            #expect(model.state.hasApproach == (route != nil))
            return route
        }
        let rook = position(5, in: Self.rookAgainstBishop)
        #expect(try approach(.position(rook)) == .approach(Self.rookAgainstBishop, from: rook))
        #expect(try approach(.position(PositionId(category: 5, subcategory: 0, index: 2)))
            == .lesson("rook-against-pawn"))
        // The same position in a lesson, a puzzle and a position of the player's own have none.
        #expect(try approach(.lesson(LessonPositionId(lesson: "lucena", index: 0))) == nil)
        let fen = services.graph.positionCatalog.position(at: rook).fen
        #expect(try approach(.matePuzzle(fen: fen, mateIn: 3)) == nil)
        #expect(try approach(.custom(fen: fen, goal: .checkmate)) == nil)
    }

    @Test func theMenuFollowsToAnotherSubcategory() async throws {
        // The last position of King vs Bishop Pawn, which has a lesson. Two Pawns vs Bishop has nothing.
        try await practise(.position(PositionId(category: 2, subcategory: 2, index: 5)), try services()) { model in
            #expect(model.state.hasApproach)
            model.send(.nextPosition)
            #expect(model.state.title == "Two Pawns vs Bishop")
            #expect(!model.state.hasApproach)
            #expect(model.route(for: .openApproach) == nil)
            model.send(.previousPosition)
            #expect(model.state.hasApproach)
        }
    }

    @Test func thePageWaitsWhileTheAppPlays() async throws {
        try await practise(.position(position(5, in: Self.rookAgainstBishop)), try services()) { model in
            #expect(model.state.canOpenApproach)
            model.send(.solve)
            #expect(model.state.activity == .solving)
            #expect(!model.state.canOpenApproach)
            #expect(model.route(for: .openApproach) == nil, "from a menu that was open before")
            model.send(.stop)
            #expect(model.state.canOpenApproach)
        }
    }

    /// Two Knights vs Pawn, position 5. White mates in 2, starting with Nf3.
    @Test func aGameGoesOnWhereItWas() async throws {
        let services = try services(), id = PositionId(category: 3, subcategory: 2, index: 4)
        func play(_ from: String, _ to: String, in model: PracticeViewModel) {
            model.send(.board(.drop(from: Square(from), to: Square(to))))
        }
        try await practise(.position(id), services) { model in
            try await showing(model) {
                play("g1", "f3", in: model)
                play("e2", "g3", in: model)
                #expect(model.state.premoves.map(\.san) == ["Ng3"])
                try await eventually("the opponent thinks") { engine.searches.count == 1 }
                try await eventually("the player hears their move") { feedback.cues.contains(.move) }
            }
            model.send(.setCovered(true))
            let before = (sounds: feedback.cues, words: feedback.announcements)

            engine.searches[0].completion.found(move: "g7g5")
            // Longer than the reply takes and then shows before a premove.
            try await Task.sleep(for: .seconds(2))
            let fen = services.graph.positionCatalog.position(at: id).fen
            #expect(services.graph.progressRepository.progress.value.attempt(at: fen) == nil)
            #expect(feedback.cues == before.sounds, "nothing sounds while the page shows")

            try await showing(model) {
                try await eventually("the player hears the reply") {
                    feedback.announcements == before.words + ["Black: pawn to g5"]
                }
                try await eventually("the reply shows") { model.state.strip.map(\.san) == ["Nf3", "g5"] }
                #expect(model.state.premoves.map(\.san) == ["Ng3"])
                model.send(.setCovered(false))
                try await eventually("the premove plays, and the result shows") { model.state.result != nil }
                #expect(model.state.result?.message == "Solved in 2 moves", "without help")
            }

            // The result stays until the player is back.
            model.send(.setCovered(true))
            try await showing(model) {
                model.send(.setCovered(false))
                #expect(model.state.result?.message == "Solved in 2 moves")
            }
            #expect(services.lastPositions.latest == id)
        }
    }

    // MARK: Layout

    /// An iPhone and an iPad, each upright and on its side.
    nonisolated private static let viewports = [(402, 724), (750, 327), (820, 1136), (1180, 746)]
        .map { CGSize(width: $0.0, height: $0.1) }

    private func height(_ state: ApproachScreenState, in viewport: CGSize) throws -> CGFloat {
        try pageHeight(of: ApproachContentView(state: state) { _ in }, in: viewport)
    }

    @Test(arguments: viewports) func everythingIsOnThePage(viewport: CGSize) throws {
        let services = try services()
        let short = page(Self.knightAgainstPawn, services).state
        var longer = short
        longer.text?.aiNote += String(repeating: "\n", count: 3)
        #expect(try height(longer, in: viewport) > height(short, in: viewport), "the note about AI")
        var without = short
        without.classicLessons = nil
        #expect(try height(without, in: viewport) < height(short, in: viewport), "the lessons to read on")

        // Below the title each lesson has a row, also where there is no text.
        let links = page(Self.rookPawnAgainstRook, services).state
        #expect(try height(links, in: viewport) > 6 * 80)
    }

    @Test(arguments: viewports) func anOpenRowMakesRoomForItsLessons(viewport: CGSize) throws {
        let model = page(Self.twoPawnsAgainstPawn, try services())
        var last = try height(model.state, in: viewport)
        for (step, lessons) in [2, 4, 5].enumerated() {
            model.send(.toggle(step))
            let next = try height(model.state, in: viewport)
            #expect(next > last + CGFloat(lessons) * 60)
            last = next
        }
    }

    @Test(arguments: viewports) func linksAreAsWideAsTheTextOfALesson(viewport: CGSize) {
        let sizes = LessonPageSizes(viewport: viewport)
        #expect(sizes.width - 2 * sizes.margin == min(600, viewport.width - 32))
    }
}
