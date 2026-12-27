@preconcurrency import EndgameCore
import Foundation

/// Puts the shared practice state into words. It keeps no state, so every wording can be tested.
enum PracticePresentation {
    // MARK: Header

    static func title(
        for start: PracticeStart, in catalog: PositionCatalog, _ lessons: LessonCatalog
    ) -> (title: String, subtitle: String) {
        switch start {
        case .position(let id):
            let subcategory = catalog.categories[Int(id.category)].subcategories[Int(id.subcategory)]
            return (subcategory.name, "Position \(id.index + 1) of \(subcategory.games.count)")
        case .lesson(let id):
            let lesson = lessons[id.lesson]
            return (lesson.name, "Position \(id.index + 1) of \(lesson.positions.count)")
        case .matePuzzle(_, let mateIn):
            return ("Mate in \(mateIn)", "Puzzle")
        case .custom:
            return ("Your position", "Practice")
        }
    }

    static func goal(_ goal: Goal, player: Side) -> String {
        "\(player.name) to play and \(goal == .checkmate ? "win" : "draw")"
    }

    /// - Parameters:
    ///   - isRecorded: Whether the result belongs in the player's progress.
    ///   - name: What a lesson calls the position.
    ///   - composer: Who composed it, for a position from the catalogue.
    static func progress(
        _ attempt: Attempt?, challenge: Challenge, isRecorded: Bool, showsMovesToMate: Bool, name: String? = nil,
        composer: Composer? = nil
    ) -> PracticeProgress {
        if let limit = challenge.moveLimit {
            return PracticeProgress(result: "Give mate within \(moves(limit.intValue))")
        }
        guard isRecorded else { return PracticeProgress(result: "Not part of your progress") }
        let result: String = switch attempt.map(onEnum(of:)) {
        case nil: "Not solved yet"
        case .failed: "Missed last time"
        case .solved(let solved):
            challenge.goal == .checkmate ? "Solved in \(moves(fullMoves(solved.halfMoves)))" : "Solved"
        }
        var progress = result
        if showsMovesToMate, let mateIn = challenge.mateIn { progress = list("Mate in \(mateIn)", result) }
        if let composer { return credit(composer, progress) }
        return PracticeProgress(result: name.map { list($0, progress) } ?? progress)
    }

    /// Where there is little room, the year goes first and then the initials, as books do it.
    private static func credit(_ composer: Composer, _ progress: String) -> PracticeProgress {
        let name = composer.name
        // "V. and M. Platov" is as short as it gets.
        let surnames = name.contains(". and ")
            ? name : name.split(separator: " ").filter { !$0.hasSuffix(".") }.joined(separator: " ")
        var forms = [composer.year.map { "\(name), \($0)" } ?? name]
        for form in [name, surnames] where form != forms.last { forms.append(form) }
        let spoken = "Composed by \(name)" + (composer.year.map { " in \($0)" } ?? "")
        // After the moves to mate, a number is enough.
        let unit = " moves"
        let isClear = progress.hasPrefix("Mate") && progress.hasSuffix(unit)
        return PracticeProgress(
            composer: forms, result: isClear ? String(progress.dropLast(unit.count)) : progress,
            spoken: "\(spoken). \(progress)"
        )
    }

    /// Some names are questions, which end by themselves.
    private static func list(_ first: String, _ second: String) -> String {
        first.hasSuffix("?") ? "\(first) \(second)" : "\(first), \(second.prefix(1).lowercased() + second.dropFirst())"
    }

    // MARK: Moves

    static func strip(_ line: [LineMove], currentIndex: Int) -> [MoveStripItem] {
        let blackStarts = line.first?.played.side == .black
        return line.enumerated().map { index, move in
            let ply = index + (blackStarts ? 1 : 0)
            let number: String? = ply.isMultiple(of: 2) ? "\(ply / 2 + 1)." : index == 0 ? "1…" : nil
            return MoveStripItem(
                id: move.id,
                number: number,
                san: move.played.san,
                spoken: "\(move.played.side.name): \(move.played.spoken)",
                isPlayed: index <= currentIndex,
                alternatives: move.alternatives.count < 2 ? [] : move.alternatives.map {
                    .init(id: $0.id, san: $0.played.san, spoken: $0.played.spoken)
                }
            )
        }
    }

    static func premoves(_ premoves: [Premove]) -> [PremoveItem] {
        premoves.enumerated().map { index, premove in
            PremoveItem(
                id: .init(value: premove.id), san: premove.san,
                spoken: "Premove \(index + 1), \(words(for: premove))"
            )
        }
    }

    // MARK: Status

    static func question(in state: PracticeUiState) -> PracticeQuestion? {
        if state.isAskingToSolveTrivialPosition { return .easyWin }
        return state.drawOffer.map { .draw(canAccept: $0.canAccept) }
    }

    /// The open question in words. `nil` when there is none.
    static func asking(_ state: PracticeUiState, player: Side) -> PracticeStatus? {
        if state.isAskingToSolveTrivialPosition {
            return PracticeStatus(title: "Finish this win for you?", isTitleNews: true)
        }
        return state.drawOffer.map { offer in
            PracticeStatus(
                title: "\(player.opposite.name) offers a draw",
                // With help, some of the moves were not the player's own.
                detail: state.isAssisted ? "It is still a draw"
                    : "You have held it for \(moves(Int(offer.moves))), and it is still a draw",
                isTitleNews: true
            )
        }
    }

    static let hintTitle = "Hint"
    /// Once the player has read the lesson's sentence.
    static let moveHintTitle = "Show move"

    /// - Parameters:
    ///   - notices: What the shared code said about the shown position, oldest first.
    ///   - sentence: What a lesson says about the position, once the player has asked for it.
    static func status(
        _ state: PracticeUiState, goal: Goal, player: Side, notices: [PracticeNotice], isOffline: Bool,
        showsMovesToMate: Bool, sentence: String? = nil
    ) -> PracticeStatus {
        if let question = asking(state, player: player) { return question }

        let mover = state.board.sideToMove
        switch state.activity {
        case .replying: return PracticeStatus(title: "\(player.opposite.name) is thinking")
        case .findingHint: return PracticeStatus(title: "Looking for a good move")
        case .solving: return PracticeStatus(title: "Solving")
        case .idle: break
        }

        if let end = state.end {
            return PracticeStatus(title: name(of: end), detail: "Step back to try something else")
        }
        let offline = isOffline ? "No connection, so the app finds moves by itself" : nil
        if let hint = state.hint {
            let spoken = words(for: hint, on: state.board)
            return PracticeStatus(
                title: "Try \(state.hintSan ?? spoken)", spokenTitle: "Try \(spoken)", detail: offline
            )
        }
        if case .engineFailed = notices.last.map(onEnum(of:)) {
            return PracticeStatus(
                title: "No move was found", detail: "Try again, or step back", offersReply: state.canRequestReply
            )
        }
        if state.canRequestReply {
            return PracticeStatus(title: "\(mover.name) to move", offersReply: true)
        }
        if let sentence { return PracticeStatus(title: sentence) }
        if state.isManual {
            return PracticeStatus(title: "\(mover.name) to move", detail: "You are moving both sides")
        }
        var status = PracticeStatus(title: state.board.isCheck ? "You are in check. Your move" : "Your move")
        let refused = notices.compactMap { $0 as? PracticeNotice.PremoveNotPossible }.last
        let news = notices.last { !($0 is PracticeNotice.PremoveNotPossible) }
        let opponent = player.opposite
        if let refused {
            // A warning takes the title, because a small screen has no room for a third line. Good news can wait.
            if let news, let warning = warning(for: news, opponent: opponent, showsMovesToMate: showsMovesToMate) {
                status.title = warning
                status.isTitleNews = true
            }
            status.detail = refusal(of: refused.premove.san, count: refused.count)
            status.spokenDetail = refusal(of: words(for: refused.premove), count: refused.count)
        } else {
            status.detail = news.flatMap {
                words(for: $0, goal: goal, opponent: opponent, showsMovesToMate: showsMovesToMate)
            } ?? offline
        }
        return status
    }

    static func words(for move: Move, on board: Board) -> String {
        words(for: move, by: board.piece(at: move.from)?.kind.name ?? move.from.name)
    }

    static func words(for premove: Premove) -> String {
        guard premove.rookMove == nil else {
            return premove.san == "O-O" ? "castles king side" : "castles queen side"
        }
        let mover = premove.move.promotion == nil ? premove.piece.kind : .pawn
        return words(for: premove.move, by: mover.name)
    }

    private static func words(for move: Move, by piece: String) -> String {
        "\(piece) to \(move.to.name)" + (move.promotion.map { ", then \($0.name)" } ?? "")
    }

    private static func refusal(of move: String, count: Int32) -> String {
        "\(count == 1 ? "Premove" : "Premoves") cleared, \(move) is not possible"
    }

    /// `nil` when the position is not worse than it should be.
    private static func warning(for notice: PracticeNotice, opponent: Side, showsMovesToMate: Bool) -> String? {
        switch onEnum(of: notice) {
        case .facingMate(let mate):
            "\(opponent.name) can " + (showsMovesToMate ? "give mate in \(moves(Int(mate.moves)))" : "force mate now")
        case .winNoLongerForced: "The win has slipped away"
        case .mateAvailable, .tablebaseUnavailable, .engineFailed, .premoveNotPossible: nil
        }
    }

    static func words(
        for notice: PracticeNotice, goal: Goal, opponent: Side, showsMovesToMate: Bool
    ) -> String? {
        switch onEnum(of: notice) {
        case .mateAvailable(let mate):
            if showsMovesToMate { return "You can give mate in \(moves(Int(mate.moves)))" }
            return goal == .checkmate ? "You are still winning" : "You can even win this now"
        case .facingMate, .winNoLongerForced:
            let warning = warning(for: notice, opponent: opponent, showsMovesToMate: showsMovesToMate)
            // The number says enough.
            if showsMovesToMate, case .facingMate = onEnum(of: notice) { return warning }
            return warning.map { $0 + ". Step back to try again" }
        case .tablebaseUnavailable, .engineFailed, .premoveNotPossible:
            return nil
        }
    }

    // MARK: Result

    /// - Parameters:
    ///   - sideToMove: The side to move in the final position.
    ///   - best: The player's best result, after this game.
    static func result(
        _ outcome: PracticeOutcome, challenge: Challenge, player: Side, sideToMove: Side, best: Attempt?
    ) -> PracticeResult {
        let taken = fullMoves(outcome.halfMoves)
        let isMate = outcome.end == .checkmate
        let playerMated = isMate && sideToMove != player

        guard outcome.goalAchieved else {
            let title = !isMate ? name(of: outcome.end) : playerMated ? "Checkmate, but late" : "You were checkmated"
            let message = if playerMated, let limit = challenge.moveLimit {
                "It took \(moves(taken)), and the goal was \(limit)"
            } else {
                drawReason(outcome.end, stuckSide: sideToMove).map { "\($0). You needed a win" }
                    ?? "Step back through the moves to find a better defence"
            }
            let brief: String? = switch outcome.end {
            case .checkmate: playerMated ? nil : "Step back to find a better defence"
            case .stalemate: nil
            // The title says why.
            default: "You needed a win"
            }
            return PracticeResult(title: title, message: message, brief: brief, isSuccess: false)
        }

        let help = "You had help, so this one does not count"
        if let reason = drawReason(outcome.end, stuckSide: sideToMove) {
            return PracticeResult(
                title: "Draw", message: outcome.isAssisted ? "\(reason). \(help)" : reason,
                brief: outcome.isAssisted ? help : shortDrawReason(outcome.end), isSuccess: true
            )
        }
        var result = PracticeResult(title: "Checkmate", message: help, isSuccess: true)
        guard !outcome.isAssisted else { return result }

        if challenge.goal == .draw {
            result.message = "Even better than the draw you needed"
            return result
        }
        if outcome.isNewBest {
            result.message = "A new best for this position"
        } else if case .solved(let solved) = best.map(onEnum(of:)), fullMoves(solved.halfMoves) < taken {
            result.message = "Your best is \(moves(fullMoves(solved.halfMoves)))"
        } else {
            result.message = "Solved in \(moves(taken))"
        }
        if challenge.moveLimit == nil, let fastest = challenge.mateIn {
            result.comparison = .init(moves: taken, fastest: fastest.intValue)
        }
        result.brief = brief(taken, isNewBest: outcome.isNewBest, best: best, fastest: result.comparison?.fastest)
        return result
    }

    /// Says in one line how fast the player won.
    private static func brief(_ taken: Int, isNewBest: Bool, best: Attempt?, fastest: Int?) -> String {
        let solved = "Solved in \(moves(taken))"
        if let fastest, taken <= fastest { return "\(solved), as fast as possible" }
        if case .solved(let best) = best.map(onEnum(of:)), fullMoves(best.halfMoves) < taken {
            return "\(solved), your best is \(fullMoves(best.halfMoves))"
        }
        let start = isNewBest ? "New best of \(moves(taken))" : solved
        return fastest.map { "\(start), the fastest is \($0)" } ?? start
    }

    /// `nil` for checkmate.
    private static func drawReason(_ end: GameEnd, stuckSide: Side) -> String? {
        switch end {
        case .checkmate: nil
        case .stalemate: "\(stuckSide.name) has no legal move"
        case .insufficientMaterial: "Neither side has enough pieces left to give mate"
        case .threefoldRepetition: "The same position came up three times"
        case .fiftyMoves: "Fifty moves went by without a capture or a pawn move"
        case .agreement: "Both sides agreed to a draw"
        }
    }

    /// `nil` when the whole reason is short enough for one line.
    private static func shortDrawReason(_ end: GameEnd) -> String? {
        switch end {
        case .insufficientMaterial: "Not enough pieces left to give mate"
        case .fiftyMoves: "No capture or pawn move in fifty moves"
        default: nil
        }
    }

    static func title(of wayOn: WayOn) -> String {
        switch wayOn {
        case .nextPosition, .lessonPosition: "Next position"
        case .randomPosition: "Random position"
        case .tryAgain: "Try again"
        case .nextLesson: "Next lesson"
        case .allLessons: "All lessons"
        }
    }

    static func name(of end: GameEnd) -> String {
        switch end {
        case .checkmate: "Checkmate"
        case .stalemate: "Stalemate"
        case .insufficientMaterial: "Not enough pieces"
        case .threefoldRepetition: "Draw by repetition"
        case .fiftyMoves: "Draw by fifty moves"
        case .agreement: "Draw by agreement"
        }
    }

    // MARK: Sharing

    static func analysisURL(for board: Board, player: Side) -> URL? {
        var components = URLComponents(string: "https://lichess.org")
        components?.path = "/analysis/standard/" + board.fen.replacingOccurrences(of: " ", with: "_")
        components?.queryItems = [URLQueryItem(name: "color", value: player.name.lowercased())]
        return components?.url
    }

    // MARK: Helpers

    /// Moves as players count them, where White's and Black's make one.
    static func fullMoves(_ halfMoves: Int32) -> Int { (Int(halfMoves) + 1) / 2 }

    static func moves(_ count: Int) -> String { count == 1 ? "1 move" : "\(count) moves" }
}
