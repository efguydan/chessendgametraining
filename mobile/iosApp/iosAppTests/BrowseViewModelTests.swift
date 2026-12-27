@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

struct BrowseViewModelTests {
    /// Two Knights vs Pawn, position 5. White mates in 2, starting with Nf3.
    private static let twoKnights = PositionId(category: 3, subcategory: 2, index: 4)

    private let services: AppServices
    private let engine = ScriptedEngine()

    init() throws { services = try AppServices.forTesting(engine: engine) }

    /// Plays from start to finish, as the practice screen does.
    private func solveTwoKnights() async throws {
        engine.replies = ["g7g5"]
        let model = try PracticeViewModel(services: services, start: .position(Self.twoKnights), resultDelay: .zero)
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        func play(_ from: String, _ to: String) {
            model.send(.board(.tap(Square(from))))
            model.send(.board(.tap(Square(to))))
        }
        play("g1", "f3")
        try await eventually("the opponent replies") { model.state.strip.count == 2 }
        play("e2", "g3")
        try await eventually("the result shows") { model.state.result != nil }
        #expect(model.state.result?.title == "Checkmate")
    }

    /// Opens a position and leaves again.
    private func visit(_ id: PositionId) async throws {
        let model = try PracticeViewModel(services: services, start: .position(id))
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await eventually("the position is remembered") { services.lastPositions.latest == id }
    }

    /// Runs `body` while something is observed, as a screen does between appearing and disappearing.
    private func observing(_ observe: @escaping () async -> Void, _ body: () async throws -> Void) async throws {
        let observation = Task { await observe() }
        defer { observation.cancel() }
        try await body()
    }

    // MARK: Home

    @Test func homeInvitesANewPlayerToTheFirstPosition() {
        let home = HomeViewModel(services: services)
        #expect(home.state.categories.map(\.total) == [37, 654, 288, 332, 267, 554, 582, 743])
        #expect(home.state.categories.allSatisfy { $0.solved == 0 && $0.fraction == 0 })
        #expect(home.state.next.title == "Your first endgame")
        #expect(home.state.next.detail == "Queen, White to win")
        #expect(home.state.next.action == "Start")
        #expect(home.route(for: .openNext) == .practice(.position(PositionId(category: 0, subcategory: 0, index: 0))))
    }

    @Test func homeContinuesWithThePositionOpenedLast() async throws {
        let home = HomeViewModel(services: services)
        // Rook Pawn vs Rook, where White starts.
        let rookEnding = PositionId(category: 5, subcategory: 6, index: 10)
        try await visit(Self.twoKnights)
        try await visit(rookEnding)

        try await observing(home.observe) {
            try await eventually("the card follows") { home.state.next.id == rookEnding }
        }
        #expect(home.state.next.title == "Rook Pawn vs Rook")
        #expect(home.state.next.detail == "Position 11, White to win")
        #expect(home.state.next.action == "Continue")
        #expect(BrowsePresentation.spoken(home.state.next) == "Continue. Rook Pawn vs Rook. Position 11, White to win")
        #expect(home.route(for: .openNext) == .practice(.position(rookEnding)))
    }

    @Test func puzzlesAreNotSomethingToContinue() async throws {
        let home = HomeViewModel(services: services)
        guard case .practice(let puzzle)? = home.route(for: .puzzle(mateIn: 3)) else {
            Issue.record("There is no puzzle")
            return
        }
        guard case .matePuzzle(_, mateIn: 3) = puzzle else {
            Issue.record("Not a mate in 3: \(puzzle)")
            return
        }
        let model = try PracticeViewModel(services: services, start: puzzle)
        try await observing(model.observe) { try await Task.sleep(for: .milliseconds(50)) }
        #expect(services.lastPositions.latest == nil)
    }

    @Test func everyButtonOnHomeLeadsSomewhere() {
        let home = HomeViewModel(services: services)
        for mateIn in home.state.puzzles { #expect(home.route(for: .puzzle(mateIn: mateIn)) != nil) }
        #expect(home.state.puzzles == Array(1...10))
        #expect(home.route(for: .random) != nil)
        #expect(home.route(for: .openLessons) == .lessons)
        #expect(home.route(for: .openCategory(5)) == .category(5))
        #expect(home.route(for: .settings) == .settings)
    }

    // MARK: Progress

    @Test func aWinShowsEverywhereAtOnce() async throws {
        let home = HomeViewModel(services: services)
        let category = CategoryViewModel(services: services, category: 3)
        #expect(category.state.title == "Knight")
        #expect(category.state.chosen == 0)

        try await solveTwoKnights()
        try await observing(home.observe) {
            try await eventually("Home counts it") { home.state.categories[3].solved == 1 }
        }
        #expect(home.state.categories.map(\.solved).reduce(0, +) == 1)

        try await observing(category.observe) {
            try await eventually("the category counts it") { category.state.subcategories[2].solved == 1 }
        }
        #expect(category.state.chosen == 2)
        #expect(category.state.cells.count == 84)
        #expect(category.state.cells[4].result == .solved(moves: 2))
        #expect(category.state.cells[4].isLastOpened)
        #expect(category.state.cells.filter { $0.result == .untouched && !$0.isLastOpened }.count == 83)

        services.graph.progressRepository.reset()
        try await observing(home.observe) {
            try await eventually("a reset clears it") { home.state.categories[3].solved == 0 }
        }
    }

    // MARK: Categories

    @Test func oneSubcategoryIsOpenAtATime() {
        let model = CategoryViewModel(services: services, category: 5)
        #expect(model.state.title == "Rook and Pawn")
        #expect(model.state.subcategories.count == 20)
        #expect(model.state.chosen == 0)
        #expect(model.state.isOpen)
        #expect(model.state.cells.count == 61)

        model.send(.toggle(6))
        #expect(model.state.chosen == 6)
        #expect(model.state.isOpen)
        #expect(model.state.cells.count == 83)

        model.send(.toggle(6))
        #expect(!model.state.isOpen)
        model.send(.choose(6))
        #expect(model.state.isOpen)
        #expect(model.route(for: model.state.cells[10].id)
            == .practice(.position(PositionId(category: 5, subcategory: 6, index: 10))))
    }

    @Test func aCategoryOpensWhereThePlayerWasInIt() async throws {
        try await visit(PositionId(category: 1, subcategory: 3, index: 140))
        try await visit(Self.twoKnights)

        let pawn = CategoryViewModel(services: services, category: 1)
        #expect(pawn.state.chosen == 3)
        #expect(pawn.state.lastOpened == .init(subcategory: 3, index: 140))
        #expect(pawn.state.cells.filter(\.isLastOpened).map(\.id.index) == [140])

        let queen = CategoryViewModel(services: services, category: 7)
        #expect(queen.state.chosen == 0)
        #expect(queen.state.lastOpened == nil)
    }

    @Test func aCategoryFollowsThePlayerButKeepsTheirChoice() async throws {
        let model = CategoryViewModel(services: services, category: 5)
        model.send(.toggle(4))
        try await visit(PositionId(category: 5, subcategory: 6, index: 0))
        try await observing(model.observe) {
            try await eventually("it follows") { model.state.chosen == 6 }
            model.send(.toggle(2))
            model.send(.toggle(2))
        }
        // Coming back without having opened anything changes nothing.
        try await observing(model.observe) { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.state.chosen == 2)
        #expect(!model.state.isOpen)
    }

    // MARK: Last positions

    @Test func lastPositionsSurviveARestartAndReordering() throws {
        let catalog = services.graph.positionCatalog
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let positions = LastPositions(catalog: catalog, directory: folder)
        #expect(positions.latest == nil)
        positions.record(PositionId(category: 5, subcategory: 6, index: 10))
        positions.record(PositionId(category: 5, subcategory: 6, index: 11))
        positions.record(Self.twoKnights)

        let again = LastPositions(catalog: catalog, directory: folder)
        #expect(again.latest == Self.twoKnights)
        #expect(again.latest(in: 5) == PositionId(category: 5, subcategory: 6, index: 11))
        #expect(again.latest(in: 0) == nil)

        // The same position used to be somewhere else, and another one no longer exists.
        let file = folder.appending(path: "last-positions.json")
        let fen = catalog.position(at: Self.twoKnights).fen
        try Data("""
        [{"category":9,"subcategory":0,"index":0,"fen":"gone"},{"category":3,"subcategory":2,"index":900,"fen":"\(fen)"}]
        """.utf8).write(to: file)
        #expect(LastPositions(catalog: catalog, directory: folder).latest == Self.twoKnights)

        try Data("damaged".utf8).write(to: file)
        #expect(LastPositions(catalog: catalog, directory: folder).latest == nil)
    }
}
