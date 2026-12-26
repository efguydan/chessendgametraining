@preconcurrency import EndgameCore
import Foundation

/// Everything the practice screen draws.
struct PracticeScreenState: Equatable {
    var title: String
    var subtitle: String
    var goal: String
    /// The player's result so far, and the moves to mate if they want to see them.
    var progress: String
    var player: Side

    var board: BoardContent
    var strip: [MoveStripItem]
    /// The move that led to the shown position. `nil` at the start.
    var currentMove: Int32?
    var canStepBack: Bool
    var canStepForward: Bool

    var status: PracticeStatus
    var activity: PracticeActivity
    var isAskingToFinish: Bool
    var isManual: Bool
    /// A hint or a solution can be asked for. Not while the app is busy.
    var canGetHelp: Bool
    var canRestart: Bool

    var hasPrevious: Bool
    var hasNext: Bool
    var analysisURL: URL?
    var result: PracticeResult?

    /// Restarting would throw away moves, so ask first.
    var losesMovesOnRestart: Bool { !strip.isEmpty }

    // Each of these buttons also stops what it started.
    var canUseSolve: Bool { canGetHelp || activity == .solving }
    var canUseHint: Bool { canGetHelp || activity == .findingHint }
}

/// One move in the strip.
struct MoveStripItem: Identifiable, Equatable {
    struct Alternative: Identifiable, Equatable {
        let id: Int32
        let san: String
        let spoken: String
    }

    let id: Int32
    /// Such as `3.`, before White's moves and before the first move.
    let number: String?
    let san: String
    let spoken: String
    /// It has been played in the shown position, rather than being ahead of it.
    let isPlayed: Bool
    /// Every move tried here, including this one. Empty when there was only this one.
    let alternatives: [Alternative]
}

struct PracticeStatus: Equatable {
    var title: String
    /// What VoiceOver says, where the title has chess notation.
    var spokenTitle: String?
    var detail: String?
    /// The opponent waits to be asked for a move.
    var offersReply = false
}

/// The sheet that ends a game.
struct PracticeResult: Equatable {
    struct Comparison: Equatable {
        let moves: Int
        let fastest: Int
    }

    var title: String
    var message: String
    var comparison: Comparison?
    /// Leads to the next position rather than to another try.
    var isSuccess: Bool
}

enum PracticeAction {
    case board(BoardAction)
    case stepBack
    case stepForward
    case goToMove(Int32)
    case removeMove(Int32)

    case hint
    case solve
    case stop
    case restart
    case requestReply
    case answerFinish(accepted: Bool, remember: Bool)

    case setManual(Bool)
    case flipBoard
    case copyPosition
    case copyMoves
    case previousPosition
    case nextPosition
    case randomPosition

    case reviewMoves
    case tryAgain
}
