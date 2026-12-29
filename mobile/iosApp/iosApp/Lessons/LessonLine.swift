@preconcurrency import EndgameCore

/// Steps through a line that the shared code has already played out: the main line of a lesson, or the example of a
/// short lesson.
struct LessonLine {
    private let start: Board
    private let startMarks: LessonMarks?
    private let steps: [LessonStep]
    private let notes: [LessonNote]
    private var sprites: PieceSprites
    /// How many moves lead to the shown position.
    private var played = 0

    /// - Parameter introduction: What to say before the first move.
    init(start: Board, startMarks: LessonMarks?, steps: [LessonStep], introduction: String) {
        self.start = start
        self.startMarks = startMarks
        self.steps = steps
        notes = LessonPresentation.notes(on: steps, introduction: introduction)
        sprites = PieceSprites(start)
    }

    /// Returns `false` when there is no such step, or when it shows already.
    mutating func go(_ step: MoveStep) -> Bool {
        let count = switch step {
        case .back: played - 1
        case .forward: played + 1
        case .to(let move): Int(move) + 1
        }
        guard count != played, (0...steps.count).contains(count) else { return false }
        played = count
        sprites.update(to: board)
        return true
    }

    var state: LessonLineState {
        var content = BoardContent(position: board, sprites: sprites.all)
        content.isFlipped = start.sideToMove == .black
        content.lastMove = played == 0 ? nil : steps[played - 1].played.move
        content.lessonMarks = played == 0 ? startMarks : steps[played - 1].marks
        return LessonLineState(
            board: content,
            strip: PracticePresentation.strip(
                steps.enumerated().map { LineMove(id: Int32($0), played: $1.played, alternatives: []) },
                currentIndex: played - 1
            ),
            currentMove: played == 0 ? nil : Int32(played - 1),
            notes: notes,
            note: notes[played]
        )
    }

    private var board: Board { played == 0 ? start : steps[played - 1].played.board }
}

/// The shown step of a line.
struct LessonLineState: Equatable {
    var board: BoardContent
    var strip: [MoveStripItem]
    /// The move that led to the shown position. `nil` at the start.
    var currentMove: Int32?
    /// What to say at the start and after each move.
    var notes: [LessonNote]
    /// The one for the shown position.
    var note: LessonNote

    var canStepBack: Bool { currentMove != nil }
    var canStepForward: Bool { currentMove != strip.last?.id }
}

struct LessonNote: Equatable {
    let text: String
    let spoken: String
    /// It only says which move was played, because the lesson has nothing to say about it.
    let isAboutTheMove: Bool
}
