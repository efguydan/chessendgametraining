@preconcurrency import EndgameCore
import Foundation

/// Plays given moves on the first practice screen, for screenshots and trial runs. `LaunchOptions` makes one.
final class Rehearsal {
    private struct Failure: Error { let reason: String }

    /// The moves of both sides, in engine notation such as `e7e8q`.
    private let moves: [String]
    private let hint: String?
    private let premoves: [String]
    private let report: URL?
    private let patience: Duration
    private var hasStarted = false

    /// - Parameters:
    ///   - hint: Asked for after the moves.
    ///   - premoves: Queued after the moves. The opponent then never replies, so that they stay.
    ///   - report: A file that gets "done" once everything has happened, or else what went wrong.
    ///   - patience: How long one step may take.
    init(
        moves: [String] = [], hint: String? = nil, premoves: [String] = [], report: URL? = nil,
        patience: Duration = .seconds(30)
    ) {
        self.moves = moves
        self.hint = hint
        self.premoves = premoves
        self.report = report
        self.patience = patience
    }

    /// Whether there is something to do on the practice screen.
    var needsPractice: Bool { !moves.isEmpty || hint != nil || !premoves.isEmpty }

    /// An engine that replies as in the given moves, and leaves the rest to another one.
    func opponent(otherwise other: any PlatformEngine) -> any PlatformEngine {
        guard needsPractice else { return other }
        return RehearsedEngine(line: moves + (hint.map { [$0] } ?? []), other: premoves.isEmpty ? other : nil)
    }

    /// The first screen shows. Reports that, unless there is more to come.
    func start() {
        if !needsPractice { finish("done") }
    }

    /// Only the first call does anything, so the player can go on to other positions.
    func play(on model: PracticeViewModel) async {
        guard needsPractice, !hasStarted else { return }
        hasStarted = true
        do {
            try await playMoves(on: model)
            try await askForHint(on: model)
            try await queuePremoves(on: model)
            finish("done")
        } catch let failure as Failure {
            finish(failure.reason)
        } catch {
            finish("The screen was closed")
        }
    }

    private func playMoves(on model: PracticeViewModel) async throws {
        for (index, move) in moves.enumerated() {
            if model.state.board.position.sideToMove == model.state.player { try play(move, on: model) }
            try await wait(for: "\(move) did not show") { model.state.strip.count > index }
        }
        if model.state.awaitsChoice { try await wait(for: "The result did not show") { model.state.result != nil } }
    }

    private func askForHint(on model: PracticeViewModel) async throws {
        guard let hint else { return }
        // A lesson first says a sentence. A second request is for the move, but not right after the first.
        try await wait(for: "\(hint) did not show as a hint", every: Motion.buttonRest) {
            if model.state.board.hint == nil, model.state.canRequestHint { model.send(.hint) }
            return model.state.board.hint != nil
        }
    }

    private func queuePremoves(on model: PracticeViewModel) async throws {
        guard !premoves.isEmpty else { return }
        try await wait(for: "The opponent does not think, so there are no premoves") { model.state.board.isPremoving }
        for (index, move) in premoves.enumerated() {
            try play(move, on: model)
            guard model.state.premoves.count == index + 1 else { throw Failure(reason: "\(move) was not queued") }
        }
    }

    /// As if the player had dragged the piece there.
    private func play(_ name: String, on model: PracticeViewModel) throws {
        guard let move = model.state.board.moves.first(where: { $0.uci == name }) else {
            throw Failure(reason: "\(name) is not possible")
        }
        model.send(.board(.drop(from: move.from, to: move.to)))
        if let piece = move.promotion { model.send(.board(.promote(piece))) }
    }

    private func wait(
        for problem: String, every pause: Duration = .milliseconds(50), until condition: () -> Bool
    ) async throws {
        let deadline = ContinuousClock.now + patience
        while !condition() {
            guard ContinuousClock.now < deadline else { throw Failure(reason: problem) }
            try await Task.sleep(for: pause)
        }
    }

    private func finish(_ text: String) {
        guard let report else { return }
        try? Data(text.utf8).write(to: report, options: .atomic)
    }
}

/// Answers with the next move of a line as long as the game follows it.
nonisolated private final class RehearsedEngine: PlatformEngine {
    /// Never answers.
    private final class Silence: SearchHandle {
        func cancel() {}
    }

    private let line: [String]
    /// Goes on after the line. `nil` when nobody does.
    private let other: (any PlatformEngine)?

    init(line: [String], other: (any PlatformEngine)?) {
        self.line = line
        self.other = other
    }

    func search(
        fen: String, moves: [String], depth: Int32, enough: Int32, milliseconds: Int32, completion: SearchCompletion
    ) -> any SearchHandle {
        if moves.count < line.count, line.starts(with: moves) {
            // Without a score, so the app says nothing about the position.
            completion.found(move: line[moves.count])
            return Silence()
        }
        return other?.search(
            fen: fen, moves: moves, depth: depth, enough: enough, milliseconds: milliseconds, completion: completion
        ) ?? Silence()
    }
}
