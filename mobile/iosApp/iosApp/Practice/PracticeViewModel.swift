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
    @ObservationIgnored private let hintRest: Duration

    @ObservationIgnored private var start: PracticeStart
    @ObservationIgnored private var game: PracticeGame
    @ObservationIgnored private var sprites: PieceSprites

    // What the screen adds to the shared state.
    @ObservationIgnored private var selected: Square?
    @ObservationIgnored private var promotion: BoardContent.Promotion?
    @ObservationIgnored private var isFlipped: Bool
    /// What the shared code said about the shown position, oldest first.
    @ObservationIgnored private var notices: (all: [PracticeNotice], position: Board)?
    @ObservationIgnored private var isOffline = false
    @ObservationIgnored private var showsResult = false
    /// The player closed the result, and still looks at the position where the game ended.
    @ObservationIgnored private var hasClosedResult = false
    /// How games ended in this attempt, by the last move. The shared code forgets it once the player steps away.
    @ObservationIgnored private var endings: [Int32: PracticeOutcome] = [:]
    /// When the player read the lesson's sentence about the position in this attempt.
    @ObservationIgnored private var sentenceReadAt: ContinuousClock.Instant?
    /// The status says that the player moves both sides, and not the sentence.
    @ObservationIgnored private var hidesSentence = false
    /// A move was played in this attempt, even if it has been removed since.
    @ObservationIgnored private var hasPlayed = false
    /// Whether the lesson was finished when this attempt began. The progress does not tell afterwards.
    @ObservationIgnored private var wasLessonFinished = false
    @ObservationIgnored private var message: String?
    @ObservationIgnored private var messageTimer: Task<Void, Never>?
    @ObservationIgnored private var resultTimer: Task<Void, Never>?

    /// - Throws: When the position to open is not a playable one.
    init(
        services: AppServices,
        start: PracticeStart,
        resultDelay: Duration = Motion.resultDelay,
        hintRest: Duration = Motion.buttonRest,
        copy: @escaping (String) -> Void = { UIPasteboard.general.string = $0 }
    ) throws {
        self.services = services
        self.start = start
        self.resultDelay = resultDelay
        self.hintRest = hintRest
        self.copy = copy
        let game = try PracticeGame(start, services: services)
        self.game = game
        sprites = PieceSprites(game.store.state.value.board)
        isFlipped = game.store.player == .black
        state = Self.header(for: start, game: game, services: services)
        beginAttempt()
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
            // The player already knows their own moves, but not when a premove is played.
            if played.side != game.store.player || shared.activity == .solving || moved.isPremove {
                services.feedback.announce("\(played.side.name): \(played.spoken)")
            }
        case .noticed(let noticed):
            if case .tablebaseUnavailable = onEnum(of: noticed.notice) {
                isOffline = true
            } else {
                if notices?.position != shared.board { notices = ([], shared.board) }
                notices?.all.append(noticed.notice)
            }
            refresh()
            // The question about an easy win has its own event, after the opponent's move.
            if !shared.isAskingToSolveTrivialPosition, let news = state.status.announcement {
                services.feedback.announce(news)
            }
        case .asked:
            // Not when the player has already answered.
            if shared.isAskingToSolveTrivialPosition, let words = PracticePresentation.easyWinQuestion.announcement {
                services.feedback.announce(words)
            }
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
        case .step(.back): step(PracticeUiAction.StepBack.shared)
        case .step(.forward): step(PracticeUiAction.StepForward.shared)
        case .step(.to(let id)): step(PracticeUiAction.GoToMove(id: id))
        case .removeMove(let id): step(PracticeUiAction.RemoveMove(id: id))

        case .hint: requestHint()
        case .solve: tell(PracticeUiAction.Solve.shared)
        case .stop: tell(PracticeUiAction.Stop.shared)
        case .restart, .tryAgain:
            isOffline = false
            beginAttempt()
            tell(PracticeUiAction.Restart.shared)
        case .requestReply: tell(PracticeUiAction.RequestReply.shared)
        case .removePremove(let id): removePremoves(PracticeUiAction.RemovePremove(id: id.value))
        case .clearPremoves: removePremoves(PracticeUiAction.ClearPremoves.shared)
        case .holdPremoves(let isHeld): game.store.onAction(PracticeUiAction.HoldPremoves(isHeld: isHeld))
        case .setAway(let isAway): game.store.onAction(PracticeUiAction.SetAway(isAway: isAway))
        case .setCovered(let isCovered): game.store.onAction(PracticeUiAction.SetCovered(isCovered: isCovered))
        case .answerFinish(let accepted, let remember):
            if remember { rememberEasyWins(accepted ? .solve : .playOn) }
            tell(PracticeUiAction.AnswerTrivialSolve(isAccepted: accepted))

        case .setManual(let isManual):
            hidesSentence = isManual
            tell(PracticeUiAction.SetManual(isManual: isManual))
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

        case .closeResult:
            showsResult = false
            hasClosedResult = true
            refresh()
        case .reviewMoves:
            showsResult = false
            step(PracticeUiAction.GoToStart.shared)
        case .openLessonPosition(let id): open(.lesson(id))
        // `route(for:)` has them.
        case .openLesson, .openLessons, .openApproach: break
        }
    }

    /// Where an action leads. `nil` when it stays on this screen.
    func route(for action: PracticeAction) -> Route? {
        switch action {
        case .openLesson(let id): .lesson(id)
        case .openLessons: .lessons
        // The menu can still be open when the app starts to play.
        case .openApproach: state.canOpenApproach ? Self.approach(from: start, in: services) : nil
        default: nil
        }
    }

    /// `nil` outside the catalogue, and where the app has nothing to say.
    private static func approach(from start: PracticeStart, in services: AppServices) -> Route? {
        guard case .position(let id) = start else { return nil }
        return ApproachPresentation.route(to: id.subcategoryId, from: id, in: services.graph.approachCatalog)
    }

    private func beginAttempt() {
        endings = [:]
        sentenceReadAt = nil
        hidesSentence = false
        hasPlayed = false
        guard case .lesson(let id) = start else { return }
        wasLessonFinished = progress.isFinished(services.graph.lessonCatalog[id.lesson])
    }

    /// Until a move is played, a lesson first says its sentence about the position, which is no help. Later hints are
    /// moves.
    private func requestHint() {
        guard let sentence = lessonPosition?.hint, sentenceReadAt == nil, !hasPlayed else {
            // A move is help, so a double tap must not go on to it.
            if let sentenceReadAt, .now - sentenceReadAt < hintRest { return }
            return tell(PracticeUiAction.RequestHint.shared)
        }
        sentenceReadAt = .now
        hidesSentence = false
        refresh()
        services.feedback.announce(sentence)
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
        repository.setPractice(repository.settings.value.practice.with(trivialPositions: choice))
    }

    private func removePremoves(_ action: PracticeUiAction) {
        let before = game.store.state.value.premoves.count
        tell(action)
        let left = game.store.state.value.premoves.count
        guard left < before else { return }
        services.feedback.play(.pickUp)
        let removed = before - left
        services.feedback.announce(
            (removed == 1 ? "Premove" : "\(removed) premoves") + (left == 0 ? " cleared" : " removed")
        )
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
        let moves = game.store.state.value.moves
        switch action {
        case .pickUp(let square):
            guard square != selected, moves.contains(where: { $0.from == square }) else { break }
            promotion = nil
            selected = square
            services.feedback.play(.pickUp)
        case .tap(let square):
            if promotion != nil {
                promotion = nil
            } else if let selected, moves.contains(where: { $0.from == selected && $0.to == square }) {
                return move(from: selected, to: square)
            } else if square != selected, moves.contains(where: { $0.from == square }) {
                selected = square
                services.feedback.play(.pickUp)
            } else {
                selected = nil
            }
        case .drop(let origin, let square):
            guard let square, moves.contains(where: { $0.from == origin && $0.to == square }) else { break }
            return move(from: origin, to: square)
        case .promote(let kind):
            guard let promotion else { break }
            return play(Move(from: promotion.from, to: promotion.to, promotion: kind))
        case .cancelPromotion:
            promotion = nil
        }
        refresh()
    }

    private func move(from: Square, to: Square) {
        let shared = game.store.state.value
        let choices = shared.moves.filter { $0.from == from && $0.to == to }
        guard choices.count > 1 else {
            if let move = choices.first { play(move) }
            return
        }
        selected = nil
        let side = shared.isPremoving ? game.store.player : shared.board.sideToMove
        promotion = .init(from: from, to: to, side: side, choices: choices.compactMap(\.promotion))
        refresh()
    }

    /// Plays a move, or queues it while the opponent is thinking. The reply may have come since the player began.
    private func play(_ move: Move) {
        guard game.store.state.value.isPremoving else { return tell(PracticeUiAction.Play(move: move)) }
        tell(PracticeUiAction.Premove(move: move))
        guard let queued = state.premoves.last else { return }
        services.feedback.play(.premove)
        services.feedback.announce(queued.spoken)
    }

    // MARK: Opening other positions

    private func neighbour(before: Bool) -> PracticeStart? {
        let catalog = services.graph.positionCatalog
        switch start {
        case .position(let id):
            return (before ? catalog.position(before: id) : catalog.position(after: id)).map(PracticeStart.position)
        case .lesson(let id):
            let lessons = services.graph.lessonCatalog
            return (before ? lessons.position(before: id) : lessons.position(after: id)).map(PracticeStart.lesson)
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
        notices = nil
        isOffline = false
        showsResult = false
        message = nil
        session += 1
        state = Self.header(for: next, game: game, services: services)
        beginAttempt()
        refresh()
    }

    // MARK: Building the state

    private var progress: PlayerProgress { services.graph.progressRepository.progress.value }

    /// `nil` outside lessons.
    private var lessonPosition: LessonPosition? {
        guard case .lesson(let id) = start else { return nil }
        return services.graph.lessonCatalog.position(at: id)
    }

    /// `nil` outside the catalogue too, even if the same position is in it.
    private var composer: Composer? {
        guard case .position(let id) = start else { return nil }
        return services.graph.positionCatalog.position(at: id).composer
    }

    /// The parts that depend only on the position that was opened. `refresh` fills in the rest.
    private static func header(
        for start: PracticeStart, game: PracticeGame, services: AppServices
    ) -> PracticeScreenState {
        let graph = services.graph
        let (title, subtitle) = PracticePresentation.title(for: start, in: graph.positionCatalog, graph.lessonCatalog)
        let board = game.store.state.value.board
        return PracticeScreenState(
            title: title,
            subtitle: subtitle,
            goal: PracticePresentation.goal(game.store.challenge.goal, player: game.store.player),
            progress: PracticeProgress(result: ""),
            player: game.store.player,
            board: BoardContent(position: board, sprites: []),
            strip: [],
            canStepBack: false,
            canStepForward: false,
            status: PracticeStatus(title: ""),
            activity: .idle,
            isManual: false,
            canSolve: false,
            canRequestHint: false,
            canRestart: false,
            hasPrevious: false,
            hasNext: false,
            isInLesson: start.isInLesson,
            hasApproach: approach(from: start, in: services) != nil
        )
    }

    private func refresh() {
        let store = game.store
        let shared = store.state.value
        let settings = services.graph.settingsRepository.settings.value.practice
        let best = progress.attempt(at: store.challenge.fen)

        if shared.board != sprites.position { sprites.update(to: shared.board) }
        if notices?.position != shared.board { notices = nil }
        if shared.outcome == nil {
            showsResult = false
            hasClosedResult = false
        }
        if !shared.line.isEmpty { hasPlayed = true }
        // What the player had begun goes on after the opponent's reply, if it still can.
        if let begun = selected, !shared.moves.contains(where: { $0.from == begun }) { selected = nil }
        if let begun = promotion, !shared.moves.contains(where: { $0.from == begun.from && $0.to == begun.to }) {
            promotion = nil
        }

        var next = state
        next.progress = PracticePresentation.progress(
            best, challenge: store.challenge, isRecorded: start.isRecorded,
            showsMovesToMate: settings.showsMovesToMate, name: lessonPosition?.title, composer: composer
        )
        next.board = BoardContent(position: shared.board, sprites: sprites.all)
        next.board.isFlipped = isFlipped
        next.board.lastMove = shared.lastMove
        next.board.spokenStepBefore = shared.stepBeforeStart.map {
            PracticePresentation.spokenWords(forStepBeforeStart: $0, by: shared.board.sideToMove.opposite)
        }
        next.board.hint = shared.hint
        next.board.selected = selected
        next.board.moves = shared.moves
        next.board.isPremoving = shared.isPremoving
        next.board.premoves = shared.premoves
        next.board.promotion = promotion

        // Premoves come after the shown move, in the place of what was played there before.
        let line = shared.premoves.isEmpty ? shared.line : Array(shared.line.prefix(Int(shared.currentIndex) + 1))
        next.strip = PracticePresentation.strip(line, currentIndex: Int(shared.currentIndex))
        next.premoves = PracticePresentation.premoves(shared.premoves)
        next.currentMove = shared.currentIndex < 0 ? nil : shared.line[Int(shared.currentIndex)].id
        // The shared code does not step while it solves, looks for a hint or waits for an answer.
        let canStep = [.idle, .replying].contains(shared.activity) && !shared.isAskingToSolveTrivialPosition
        next.canStepBack = canStep && shared.canStepBack
        next.canStepForward = canStep && shared.canStepForward

        let hasReadSentence = sentenceReadAt != nil && !hasPlayed
        let sentence = hasReadSentence && !hidesSentence ? lessonPosition?.hint : nil
        next.status = message.map { PracticeStatus(title: $0) } ?? PracticePresentation.status(
            shared, goal: store.challenge.goal, player: store.player, notices: notices?.all ?? [], isOffline: isOffline,
            showsMovesToMate: settings.showsMovesToMate, sentence: sentence
        )
        next.hintTitle = hasReadSentence && shared.hint == nil
            ? PracticePresentation.moveHintTitle : PracticePresentation.hintTitle
        next.activity = shared.activity
        next.isAskingToFinish = shared.isAskingToSolveTrivialPosition
        next.isManual = shared.isManual
        next.canSolve = shared.canMove || shared.canRequestReply || shared.activity == .replying
        next.canRequestHint = shared.canRequestHint
        // In a lesson it also brings the sentence back.
        next.canRestart = !shared.line.isEmpty || shared.isAssisted || shared.isManual || start.isInLesson && hasPlayed
        next.hasPrevious = neighbour(before: true) != nil
        next.hasNext = neighbour(before: false) != nil
        next.analysisURL = PracticePresentation.analysisURL(for: shared.board, player: store.player)
        next.result = showsResult ? shared.outcome.map {
            result(of: $0, sideToMove: shared.board.sideToMove, best: best)
        } : nil
        if let outcome = shared.outcome, let move = next.currentMove { endings[move] = outcome }
        next.awaitsChoice = shared.outcome != nil && !hasClosedResult
        // Not in the moment before the result shows.
        let leadsOn = shared.end != nil && (shared.outcome == nil || hasClosedResult)
        next.wayOn = leadsOn ? next.currentMove.flatMap { endings[$0] }.map {
            result(of: $0, sideToMove: shared.board.sideToMove, best: best).wayOn(hasNext: next.hasNext)
        } : nil

        let hintArrived = next.board.hint != nil && next.board.hint != state.board.hint
        if next != state { state = next }
        if hintArrived { services.feedback.announce(next.status.spokenTitle ?? next.status.title) }
    }

    private func result(of outcome: PracticeOutcome, sideToMove: Side, best: Attempt?) -> PracticeResult {
        let store = game.store
        let result = PracticePresentation.result(
            outcome, challenge: store.challenge, player: store.player, sideToMove: sideToMove, best: best
        )
        guard outcome.goalAchieved, case .lesson(let id) = start else { return result }
        let lessons = services.graph.lessonCatalog
        let next = lessons.next(after: id, progress: progress, wasFinished: wasLessonFinished)
        return LessonPresentation.result(result, of: outcome, in: lessons[id.lesson], next: next, lessons: lessons)
    }
}

private extension PracticeUiState {
    /// A move now is a premove.
    var isPremoving: Bool { activity == .replying }

    /// What the player can do on the board now.
    var moves: [Move] { isPremoving ? possiblePremoves : legalMoves }
}

/// Owns a shared store and disposes of it, which stops the engine, once nobody needs it.
private final class PracticeGame {
    let store: PracticeStore

    init(_ start: PracticeStart, services: AppServices) throws {
        let graph = services.graph
        let challenge = switch start {
        case .position(let id): Challenge(position: graph.positionCatalog.position(at: id))
        case .lesson(let id): Challenge(position: graph.lessonCatalog.position(at: id).endgame)
        case .matePuzzle(let fen, let mateIn): Challenge(puzzle: fen, mateIn: Int32(mateIn))
        case .custom(let fen, let goal): Challenge(fen: fen, goal: goal, mateIn: nil, moveLimit: nil)
        }
        store = try graph.practiceStoreFactory.create(
            challenge: challenge, player: nil, recordsResult: start.isRecorded
        )
    }

    deinit { store.dispose() }
}
