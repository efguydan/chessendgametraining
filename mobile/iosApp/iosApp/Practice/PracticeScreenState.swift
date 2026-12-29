@preconcurrency import EndgameCore
import Foundation

/// Everything the practice screen draws.
struct PracticeScreenState: Equatable {
    var title: String
    var subtitle: String
    var goal: String
    var progress: PracticeProgress
    var player: Side

    var board: BoardContent
    var strip: [MoveStripItem]
    /// The move that led to the shown position. `nil` at the start.
    var currentMove: Int32?
    var canStepBack: Bool
    var canStepForward: Bool
    /// The moves that wait for the opponent's reply.
    var premoves: [PremoveItem] = []

    var status: PracticeStatus
    var activity: PracticeActivity
    /// Whether to finish an easy win, in the place of the status and the tools. The game waits for the answer.
    var isAskingToFinish = false
    var isManual: Bool
    /// Also while the opponent thinks, which it interrupts.
    var canSolve: Bool
    var canRequestHint: Bool
    var hintTitle = PracticePresentation.hintTitle
    var canRestart: Bool

    var hasPrevious: Bool
    var hasNext: Bool
    var isInLesson = false
    /// The app has something to say about how to approach the position.
    var hasApproach = false
    var analysisURL: URL?
    var result: PracticeResult?
    /// Where the main button leads while the shown position is over and the player has closed the result.
    var wayOn: WayOn?
    /// The game has just ended, and the result shows or is about to. The tools wait for it: the system shows one thing
    /// at a time, so the question before a restart and the sheet would push each other out.
    var awaitsChoice = false

    /// Restarting would throw away moves, so ask first.
    var losesMovesOnRestart: Bool { !strip.isEmpty }

    // Each of these buttons also stops what it started.
    var canUseSolve: Bool { canSolve || activity == .solving }
    var canUseHint: Bool { canRequestHint || activity == .findingHint }
    /// Not while the app plays, because its moves would then run unseen.
    var canOpenApproach: Bool { activity != .solving }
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

/// One premove in the strip.
struct PremoveItem: Identifiable, Equatable {
    /// Of its own type, because the strip also has moves, whose numbers overlap with these.
    struct ID: Hashable { let value: Int32 }

    let id: ID
    let san: String
    let spoken: String
}

/// The line under the goal.
struct PracticeProgress: Equatable {
    /// Who composed the position: the names with the year, and then shorter forms for where there is less room. Empty
    /// when it does not say.
    var composer: [String] = []
    /// What a lesson calls the position, the moves to mate if the player wants to see them, and their result so far.
    var result: String
    /// What VoiceOver says, where it is not `text`.
    var spoken: String?

    var text: String { lines.first ?? result }
    /// The whole line, and then shorter ones.
    var lines: [String] { composer.isEmpty ? [result] : composer.map { "\($0). \(result)" } }
}

struct PracticeStatus: Equatable {
    var title: String
    /// What VoiceOver says, where the title has chess notation.
    var spokenTitle: String?
    var detail: String?
    var spokenDetail: String?
    /// The title asks something or says something about the position, and not only whose turn it is.
    var isTitleNews = false
    /// The opponent waits to be asked for a move.
    var offersReply = false

    /// What VoiceOver says when it changes.
    var announcement: String? {
        let news = [isTitleNews ? title : nil, spokenDetail ?? detail].compactMap(\.self)
        return news.isEmpty ? nil : news.joined(separator: ". ")
    }
}

/// The sheet that ends a game.
struct PracticeResult: Equatable {
    struct Comparison: Equatable {
        let moves: Int
        let fastest: Int
    }

    var title: String
    var message: String
    /// What the sheet on a phone says in place of `message` and the comparison. `nil` when `message` will do.
    var brief: String?
    var comparison: Comparison?
    /// Leads to the next position rather than to another try.
    var isSuccess: Bool
    /// Where a lesson goes on after a success. `nil` outside lessons.
    var lessonStep: LessonStepAfterResult?
}

/// What the main button offers after a game.
enum WayOn: Equatable {
    case nextPosition
    case randomPosition
    case tryAgain
    case lessonPosition(LessonPositionId)
    /// A lesson by its id.
    case nextLesson(String)
    case allLessons

    var action: PracticeAction {
        switch self {
        case .nextPosition: .nextPosition
        case .randomPosition: .randomPosition
        case .tryAgain: .tryAgain
        case .lessonPosition(let id): .openLessonPosition(id)
        case .nextLesson(let id): .openLesson(id)
        case .allLessons: .openLessons
        }
    }
}

extension PracticeResult {
    /// Leads on after a success, and otherwise to another try.
    func wayOn(hasNext: Bool) -> WayOn {
        guard isSuccess else { return .tryAgain }
        return switch lessonStep {
        case nil: hasNext ? .nextPosition : .randomPosition
        case .position(let id): .lessonPosition(id)
        case .samePosition: .tryAgain
        case .nextLesson(let lesson): .nextLesson(lesson.id)
        case .allFinished: .allLessons
        }
    }
}

enum LessonStepAfterResult: Equatable {
    case position(LessonPositionId)
    /// Only this position is left, because it was solved with help.
    case samePosition
    case nextLesson(NextLesson)
    /// Every lesson is finished.
    case allFinished
}

/// The lesson that follows a finished one.
struct NextLesson: Equatable {
    let id: String
    let name: String
    let board: BoardContent
}

enum PracticeAction {
    case board(BoardAction)
    case step(MoveStep)
    case removeMove(Int32)

    case hint
    case solve
    case stop
    case restart
    case requestReply
    case removePremove(PremoveItem.ID)
    case clearPremoves
    /// Keeps the next premove back until the player has decided.
    case holdPremoves(Bool)
    /// The player went to another app, or came back.
    case setAway(Bool)
    /// Another screen lies over the game, or is gone again.
    case setCovered(Bool)
    case answerFinish(accepted: Bool, remember: Bool)

    case setManual(Bool)
    case flipBoard
    case copyPosition
    case copyMoves
    case previousPosition
    case nextPosition
    case randomPosition

    /// Leaves the board as it is.
    case closeResult
    /// Goes back to the start, to step through the game.
    case reviewMoves
    case tryAgain
    /// Goes to another position of the lesson.
    case openLessonPosition(LessonPositionId)
    case openLesson(String)
    case openLessons
    case openApproach
}
