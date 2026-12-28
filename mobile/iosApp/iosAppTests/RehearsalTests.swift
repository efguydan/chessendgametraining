@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

/// Moves that launch arguments play, for screenshots.
struct RehearsalTests {
    /// Only gets what the given moves leave open.
    private let engine = ScriptedEngine()

    /// Plays on a practice screen until the report is there.
    private func rehearse(
        _ lesson: String, _ index: Int32, _ arguments: String...,
        body: (PracticeViewModel, String) async throws -> Void
    ) async throws {
        let start = PracticeStart.lesson(LessonPositionId(lesson: lesson, index: index))
        try await rehearse(start, arguments, body: body)
    }

    private func rehearse(
        _ start: PracticeStart, _ arguments: [String], patience: Duration = .seconds(30),
        body: (PracticeViewModel, String) async throws -> Void
    ) async throws {
        let report = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: report) }
        let options = LaunchOptions(arguments: arguments + ["-report", report.path(percentEncoded: false)])
        let rehearsal = try #require(options.rehearsal(patience: patience))

        let services = try AppServices.forTesting(engine: engine, rehearsal: rehearsal)
        options.apply(to: services)
        let model = try PracticeViewModel(services: services, start: start, resultDelay: .zero, copy: { _ in })
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        rehearsal.start()
        #expect(!FileManager.default.fileExists(atPath: report.path(percentEncoded: false)), "nothing is played yet")
        await rehearsal.play(on: model)
        try await body(model, String(contentsOf: report, encoding: .utf8))
    }

    @Test func theMovesOfBothSidesArePlayed() async throws {
        try await rehearse("opposite-bishops-fortress", 3, "-moves", "a5a6 d2b4") { model, report in
            #expect(report == "done")
            #expect(model.state.strip.map(\.san) == ["a6", "Bb4"])
            #expect(model.state.status.title == "Your move")
            #expect(engine.searches.isEmpty)
        }
    }

    @Test func afterThemTheOpponentPlaysAsUsual() async throws {
        try await rehearse("opposite-bishops-fortress", 3, "-moves", "a5a6 d2b4") { model, _ in
            model.send(.board(.drop(from: Square("f5"), to: Square("f6"))))
            try await eventually("the engine is asked") { engine.searches.count == 1 }
            #expect(engine.searches.first?.moves == ["a5a6", "d2b4", "f5f6"])
        }
    }

    @Test func theyCanEndTheGame() async throws {
        let moves = "c3f6 b8a7 f6e5 a7a8 c6c7 a8a7 e5d4 a7a8 c4d5"
        try await rehearse("two-bishops-mate", 0, "-moves", moves) { model, report in
            #expect(report == "done")
            #expect(model.state.result?.title == "Checkmate")
            #expect(model.state.result?.brief == "Solved in 5 moves, as fast as possible")
        }
    }

    @Test func aPawnCanPromote() async throws {
        let start = PracticeStart.custom(fen: "8/P6k/8/8/8/8/8/K7 w - - 0 1", goal: .checkmate)
        try await rehearse(start, ["-moves", "a7a8r"]) { model, report in
            #expect(report == "done")
            #expect(model.state.strip.map(\.san) == ["a8=R"])
        }
    }

    @Test func aHintIsTheGivenMove() async throws {
        try await rehearse("bishop-and-knight-mate", 1, "-hint", "d5f4") { model, report in
            #expect(report == "done")
            #expect(model.state.board.hint?.uci == "d5f4", "and not only the lesson's sentence")
            #expect(model.state.status.title == "Try Nf4")
        }
    }

    @Test func premovesWaitForAReplyThatNeverComes() async throws {
        try await rehearse("shouldering", 1, "-moves", "f7e6", "-queue", "e6d5 d5c6 c6b7") { model, report in
            #expect(report == "done")
            #expect(model.state.premoves.map(\.san) == ["Kd5", "Kc6", "Kb7"])
            #expect(model.state.status.title == "Black is thinking")
            #expect(engine.searches.isEmpty)
        }
    }

    @Test(arguments: [
        (["-moves", "a5a7"], "a5a7 is not possible"),
        (["-moves", "a5a6 d2a1"], "d2a1 did not show"),
        (["-queue", "a5a6"], "The opponent does not think, so there are no premoves"),
        (["-moves", "a5a6", "-queue", "a6b8"], "a6b8 is not possible")
    ])
    func whatIsNotPossibleIsReported(arguments: [String], problem: String) async throws {
        let start = PracticeStart.lesson(LessonPositionId(lesson: "opposite-bishops-fortress", index: 3))
        try await rehearse(start, arguments, patience: .seconds(1)) { _, report in #expect(report == problem) }
    }

    @Test func onlyTheFirstScreenPlaysThem() async throws {
        let rehearsal = Rehearsal(moves: ["a5a6", "d2b4"])
        let services = try AppServices.forTesting(engine: engine, rehearsal: rehearsal)
        let start = PracticeStart.lesson(LessonPositionId(lesson: "opposite-bishops-fortress", index: 3))
        for moves in [2, 0] {
            let model = try PracticeViewModel(services: services, start: start)
            let observation = Task { await model.observe() }
            defer { observation.cancel() }
            await rehearsal.play(on: model)
            #expect(model.state.strip.count == moves)
        }
    }

    @Test func withoutMovesTheFirstScreenIsEnough() throws {
        let report = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: report) }
        let options = LaunchOptions(arguments: ["-lesson", "lucena", "-report", report.path(percentEncoded: false)])
        let rehearsal = try #require(options.rehearsal())
        #expect(!rehearsal.needsPractice)
        rehearsal.start()
        #expect(try String(contentsOf: report, encoding: .utf8) == "done")
        #expect(LaunchOptions(arguments: ["-lesson", "lucena"]).rehearsal() == nil)
    }

    @Test func theyNeverReachThePlayersOwnProgress() {
        func directory(_ arguments: String...) -> URL? { LaunchOptions(arguments: arguments).storageDirectory }
        #expect(directory("-lesson", "lucena.1") == nil)
        for arguments in [["-moves", "f7e6"], ["-hint", "d5f4"], ["-queue", "e6d5"]] {
            let folder = LaunchOptions(arguments: arguments).storageDirectory
            #expect(folder?.path().hasPrefix(URL.temporaryDirectory.path()) == true)
        }
        #expect(directory("-moves", "f7e6", "-storage", "/tmp/trial")?.path() == "/tmp/trial/")
    }

    @Test func theTablebaseDoesNotReplyInTheirPlace() throws {
        let options = LaunchOptions(arguments: ["-moves", "a5a6 d2b4", "-tablebase", "on"])
        let services = try AppServices.forTesting(engine: engine, rehearsal: options.rehearsal())
        options.apply(to: services)
        #expect(!services.graph.settingsRepository.settings.value.practice.useTablebase)
    }
}
