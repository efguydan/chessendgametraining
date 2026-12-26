@preconcurrency import EndgameCore
import Observation
import UIKit

/// Runs the practice screen over the shared `PracticeStore`, and opens other positions in its place.
@Observable
final class PracticeViewModel {
    private(set) var state: PracticeScreenState
    /// Changes when another position is opened, so the view observes the new store.
    private(set) var session = 0

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let copy: (String) -> Void
    @ObservationIgnored private let resultDelay: Duration

    @ObservationIgnored private var start: PracticeStart
    @ObservationIgnored private var game: PracticeGame
    @ObservationIgnored private var sprites: PieceSprites

    // What the screen adds to the shared state.
    @ObservationIgnored private var selected: Square?
    @ObservationIgnored private var promotion: BoardContent.Promotion?
    @ObservationIgnored private var isFlipped: Bool
    @ObservationIgnored private var notice: (words: PracticeNotice, position: Board)?
    @ObservationIgnored private var isOffline = false
    @ObservationIgnored private var showsResult = false
    @ObservationIgnored private var message: String?
    @ObservationIgnored private var messageTimer: Task<Void, Never>?
    @ObservationIgnored private var resultTimer: Task<Void, Never>?

    /// - Throws: When the position to open is not a playable one.
    init(
        services: AppServices,
        start: PracticeStart,
        resultDelay: Duration = Motion.resultDelay,
        copy: @escaping (String) -> Void = { UIPasteboard.general.string = $0 }
    ) throws {
        self.services = services
        self.start = start
        self.resultDelay = resultDelay
        self.copy = copy
        let game = try PracticeGame(start, services: services)
        self.game = game
        sprites = PieceSprites(game.store.state.value.board)
        isFlipped = game.store.player == .black
        state = Self.header(for: start, game: game, services: services)
        refresh()
    }

    // MARK: Observing

    /// Follows the shared store until the task is cancelled, and remembers the position as the last one opened.
    /// Run it again whenever `session` changes.
    func observe() async {
        let store = game.store
        let graph = services.graph
        if case .position(let id) = start { services.lastPositions.record(id) }
        store.onAction(PracticeUiAction.Begin.shared)
        let tasks = [
            Task { for await _ in store.state { refresh() } },
            Task { for await event in store.events { receive(event) } },
            Task { for await _ in graph.progressRepository.progress { refresh() } },
            Task { for await _ in graph.settingsRepository.settings { refresh() } }
        ]
        await withTaskCancellationHandler {
            for task in tasks { await task.value }
        } onCancel: {
            tasks.forEach { $0.cancel() }
        }
    }

    private func receive(_ event: PracticeUiEvent) {
        let shared = game.store.state.value
        switch onEnum(of: event) {
        case .moved(let moved):
            let played = moved.played
            services.feedback.play(played.board.isCheck ? .check : played.isCapture ? .capture : .move)
            if played.side != game.store.player || shared.activity == .solving {
                services.feedback.announce("\(played.side.name): \(played.spoken)")
            }
        case .noticed(let noticed):
            if case .tablebaseUnavailable = onEnum(of: noticed.notice) {
                isOffline = true
            } else {
                notice = (noticed.notice, shared.board)
            }
            refresh()
            if let detail = state.status.detail { services.feedback.announce(detail) }
        case .finished(let finished):
            services.feedback.play(finished.outcome.goalAchieved ? .solved : .missed)
            showResult(of: finished.outcome)
        }
    }

    private func showResult(of outcome: PracticeOutcome) {
        resultTimer?.cancel()
        resultTimer = Task {
            try? await Task.sleep(for: resultDelay)
            guard !Task.isCancelled, game.store.state.value.outcome == outcome else { return }
            showsResult = true
            refresh()
        }
    }

    // MARK: Acting

    func send(_ action: PracticeAction) {
        switch action {
        case .board(let action): play(action)
        case .stepBack: step(PracticeUiAction.StepBack.shared)
        case .stepForward: step(PracticeUiAction.StepForward.shared)
        case .goToMove(let id): step(PracticeUiAction.GoToMove(id: id))
        case .removeMove(let id): step(PracticeUiAction.RemoveMove(id: id))

        case .hint: tell(PracticeUiAction.RequestHint.shared)
        case .solve: tell(PracticeUiAction.Solve.shared)
        case .stop: tell(PracticeUiAction.Stop.shared)
        case .restart, .tryAgain:
            isOffline = false
            tell(PracticeUiAction.Restart.shared)
        case .requestReply: tell(PracticeUiAction.RequestReply.shared)
        case .answerFinish(let accepted, let remember):
            if remember { rememberEasyWins(accepted ? .solve : .playOn) }
            tell(PracticeUiAction.AnswerTrivialSolve(isAccepted: accepted))

        case .setManual(let isManual): tell(PracticeUiAction.SetManual(isManual: isManual))
        case .flipBoard:
            isFlipped.toggle()
            refresh()
        case .copyPosition:
            copy(game.store.state.value.board.fen)
            show(message: "Position copied")
        case .copyMoves:
            copy(game.store.pgn)
            show(message: "Moves copied")
        case .previousPosition: open(neighbour(before: true))
        case .nextPosition: open(neighbour(before: false))
        case .randomPosition: open(services.graph.positionCatalog.randomPosition().map(PracticeStart.position))

        case .reviewMoves:
            showsResult = false
            step(PracticeUiAction.GoToStart.shared)
        }
    }

    private func tell(_ action: PracticeUiAction) {
        selected = nil
        promotion = nil
        game.store.onAction(action)
        refresh()
    }

    private func step(_ action: PracticeUiAction) {
        let before = game.store.state.value.board
        tell(action)
        if game.store.state.value.board != before { services.feedback.play(.pickUp) }
    }

    private func rememberEasyWins(_ choice: TrivialPositions) {
        let repository = services.graph.settingsRepository
        let old = repository.settings.value.practice
        repository.setPractice(PracticeSettings(
            useTablebase: old.useTablebase, countsRepetition: old.countsRepetition, searchDepth: old.searchDepth,
            searchSeconds: old.searchSeconds, trivialPositions: choice, showsMovesToMate: old.showsMovesToMate
        ))
    }

    private func show(message: String) {
        self.message = message
        refresh()
        services.feedback.announce(message)
        messageTimer?.cancel()
        messageTimer = Task {
            try? await Task.sleep(for: Motion.messageTime)
            guard !Task.isCancelled else { return }
            self.message = nil
            refresh()
        }
    }

    // MARK: Playing on the board

    private func play(_ action: BoardAction) {
        let legalMoves = game.store.state.value.legalMoves
        switch action {
        case .tap(let square):
            if promotion != nil {
                promotion = nil
            } else if let selected, legalMoves.contains(where: { $0.from == selected && $0.to == square }) {
                return move(from: selected, to: square)
            } else if square != selected, legalMoves.contains(where: { $0.from == square }) {
                selected = square
                services.feedback.play(.pickUp)
            } else {
                selected = nil
            }
        case .drop(let origin, let square):
            guard let square, legalMoves.contains(where: { $0.from == origin && $0.to == square }) else { break }
            return move(from: origin, to: square)
        case .promote(let kind):
            guard let promotion else { break }
            return tell(PracticeUiAction.Play(move: Move(from: promotion.from, to: promotion.to, promotion: kind)))
        case .cancelPromotion:
            promotion = nil
        }
        refresh()
    }

    private func move(from: Square, to: Square) {
        let shared = game.store.state.value
        let choices = shared.legalMoves.filter { $0.from == from && $0.to == to }
        guard choices.count > 1 else {
            if let move = choices.first { tell(PracticeUiAction.Play(move: move)) }
            return
        }
        selected = nil
        promotion = .init(from: from, to: to, side: shared.board.sideToMove, choices: choices.compactMap(\.promotion))
        refresh()
    }

    // MARK: Opening other positions

    private func neighbour(before: Bool) -> PracticeStart? {
        let catalog = services.graph.positionCatalog
        switch start {
        case .position(let id):
            return (before ? catalog.position(before: id) : catalog.position(after: id)).map(PracticeStart.position)
        case .matePuzzle(_, let mateIn):
            guard !before else { return nil }
            return catalog.randomMatePuzzle(mateIn: Int32(mateIn)).map { .matePuzzle(fen: $0, mateIn: mateIn) }
        case .custom:
            return nil
        }
    }

    private func open(_ next: PracticeStart?) {
        guard let next, let game = try? PracticeGame(next, services: services) else { return }
        messageTimer?.cancel()
        resultTimer?.cancel()
        start = next
        self.game = game
        sprites.replace(with: game.store.state.value.board)
        selected = nil
        promotion = nil
        isFlipped = game.store.player == .black
        notice = nil
        isOffline = false
        showsResult = false
        message = nil
        session += 1
        state = Self.header(for: next, game: game, services: services)
        refresh()
    }

    // MARK: Building the state

    /// The parts that depend only on the position that was opened. `refresh` fills in the rest.
    private static func header(
        for start: PracticeStart, game: PracticeGame, services: AppServices
    ) -> PracticeScreenState {
        let (title, subtitle) = PracticePresentation.title(for: start, in: services.graph.positionCatalog)
        let board = game.store.state.value.board
        return PracticeScreenState(
            title: title,
            subtitle: subtitle,
            goal: PracticePresentation.goal(game.store.challenge.goal, player: game.store.player),
            progress: "",
            player: game.store.player,
            board: BoardContent(position: board, sprites: []),
            strip: [],
            canStepBack: false,
            canStepForward: false,
            status: PracticeStatus(title: ""),
            activity: .idle,
            isAskingToFinish: false,
            isManual: false,
            canGetHelp: false,
            canRestart: false,
            hasPrevious: false,
            hasNext: false
        )
    }

    private func refresh() {
        let store = game.store
        let shared = store.state.value
        let settings = services.graph.settingsRepository.settings.value.practice
        let best = services.graph.progressRepository.progress.value.attempt(at: store.challenge.fen)

        if shared.board != sprites.position { sprites.update(to: shared.board) }
        if notice?.position != shared.board { notice = nil }
        if shared.outcome == nil { showsResult = false }
        if !shared.canMove {
            selected = nil
            promotion = nil
        }

        var next = state
        next.progress = PracticePresentation.progress(
            best, challenge: store.challenge, isRecorded: start.isRecorded,
            showsMovesToMate: settings.showsMovesToMate
        )
        next.board = BoardContent(position: shared.board, sprites: sprites.all)
        next.board.isFlipped = isFlipped
        next.board.lastMove = shared.lastMove
        next.board.hint = shared.hint
        next.board.selected = selected
        next.board.legalMoves = shared.legalMoves
        next.board.promotion = promotion

        next.strip = PracticePresentation.strip(shared.line, currentIndex: Int(shared.currentIndex))
        next.currentMove = shared.currentIndex < 0 ? nil : shared.line[Int(shared.currentIndex)].id
        // The shared code does not step while it is busy or waits for an answer.
        let canStep = shared.activity == .idle && !shared.isAskingToSolveTrivialPosition
        next.canStepBack = canStep && shared.canStepBack
        next.canStepForward = canStep && shared.canStepForward

        next.status = message.map { PracticeStatus(title: $0) } ?? PracticePresentation.status(
            shared, goal: store.challenge.goal, player: store.player, notice: notice?.words, isOffline: isOffline,
            showsMovesToMate: settings.showsMovesToMate
        )
        next.activity = shared.activity
        next.isAskingToFinish = shared.isAskingToSolveTrivialPosition
        next.isManual = shared.isManual
        next.canGetHelp = shared.canMove
        next.canRestart = !shared.line.isEmpty || shared.isAssisted || shared.isManual
        next.hasPrevious = neighbour(before: true) != nil
        next.hasNext = neighbour(before: false) != nil
        next.analysisURL = PracticePresentation.analysisURL(for: shared.board, player: store.player)
        next.result = showsResult ? shared.outcome.map {
            PracticePresentation.result(
                $0, challenge: store.challenge, player: store.player, sideToMove: shared.board.sideToMove, best: best
            )
        } : nil

        let hintArrived = next.board.hint != nil && next.board.hint != state.board.hint
        if next != state { state = next }
        if hintArrived { services.feedback.announce(next.status.spokenTitle ?? next.status.title) }
    }
}

/// Owns a shared store and disposes of it, which stops the engine, once nobody needs it.
private final class PracticeGame {
    let store: PracticeStore

    init(_ start: PracticeStart, services: AppServices) throws {
        let graph = services.graph
        let challenge = switch start {
        case .position(let id): Challenge(position: graph.positionCatalog.position(at: id))
        case .matePuzzle(let fen, let mateIn): Challenge(puzzle: fen, mateIn: Int32(mateIn))
        case .custom(let fen, let goal): Challenge(fen: fen, goal: goal, mateIn: nil, moveLimit: nil)
        }
        store = try graph.practiceStoreFactory.create(
            challenge: challenge, player: nil, recordsResult: start.isRecorded
        )
    }

    deinit { store.dispose() }
}
