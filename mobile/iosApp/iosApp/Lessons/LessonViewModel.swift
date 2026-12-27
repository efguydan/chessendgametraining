import Combine
@preconcurrency import EndgameCore
import Observation

/// Shows one lesson with the player's progress, and steps through its main line.
///
/// An `ObservableObject` only so that `@StateObject` makes it once. The changes come from `@Observable`.
@Observable
final class LessonViewModel: ObservableObject {
    private(set) var state: LessonScreenState
    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let lesson: Lesson
    @ObservationIgnored private var sprites: PieceSprites
    /// How many moves of the main line lead to the shown position.
    @ObservationIgnored private var played = 0

    init(services: AppServices, lesson id: String) {
        self.services = services
        let lesson = services.graph.lessonCatalog[id]
        self.lesson = lesson
        sprites = PieceSprites(lesson.start)
        let progress = services.graph.progressRepository.progress.value
        let notes = LessonPresentation.notes(of: lesson)
        state = LessonScreenState(
            title: lesson.name,
            otherNames: LessonPresentation.otherNames(of: lesson),
            paragraphs: lesson.paragraphs,
            mistake: LessonPresentation.mistake(of: lesson),
            board: BoardContent(position: lesson.start, sprites: []),
            strip: [],
            notes: notes,
            note: notes[0],
            positions: LessonPresentation.positions(of: lesson, progress: progress),
            main: .position(0)
        )
        refresh()
    }

    /// Follows the progress until the task is cancelled.
    func observe() async {
        for await _ in services.graph.progressRepository.progress { refresh() }
    }

    func send(_ action: LessonAction) {
        switch action {
        case .step(.back): show(played - 1)
        case .step(.forward): show(played + 1)
        case .step(.to(let move)): show(Int(move) + 1)
        // `route(for:)` has them.
        case .openPosition, .main: break
        }
    }

    /// Where an action leads. `nil` when it stays on this screen.
    func route(for action: LessonAction) -> Route? {
        switch action {
        case .step: nil
        case .openPosition(let index): .practice(.lesson(LessonPositionId(lesson: lesson.id, index: Int32(index))))
        case .main:
            switch state.main {
            case .position(let index): route(for: .openPosition(index))
            case .nextLesson(let id): .lesson(id)
            }
        }
    }

    private func show(_ count: Int) {
        guard count != played, (0...lesson.line.count).contains(count) else { return }
        played = count
        sprites.update(to: board)
        refresh()
        services.feedback.play(.pickUp)
        services.feedback.announce(state.note.spoken)
    }

    private var board: Board { played == 0 ? lesson.start : lesson.line[played - 1].played.board }

    private func refresh() {
        let progress = services.graph.progressRepository.progress.value
        var next = state
        next.board = BoardContent(position: board, sprites: sprites.all)
        next.board.isFlipped = lesson.start.sideToMove == .black
        next.board.lastMove = played == 0 ? nil : lesson.line[played - 1].played.move
        next.strip = PracticePresentation.strip(
            lesson.line.enumerated().map { LineMove(id: Int32($0), played: $1.played, alternatives: []) },
            currentIndex: played - 1
        )
        next.currentMove = played == 0 ? nil : Int32(played - 1)
        next.note = next.notes[played]
        next.positions = LessonPresentation.positions(of: lesson, progress: progress)
        next.main = main(progress)
        if next != state { state = next }
    }

    private func main(_ progress: PlayerProgress) -> LessonMainStep {
        if let unsolved = progress.firstUnsolvedPosition(in: lesson) { return .position(Int(unsolved.index)) }
        let last = LessonPositionId(lesson: lesson.id, index: Int32(lesson.positions.count - 1))
        let next = services.graph.lessonCatalog.next(after: last, progress: progress, wasFinished: true)
        guard case .lessonFinished(let finished) = onEnum(of: next), let lesson = finished.nextLesson else {
            return .position(0)
        }
        return .nextLesson(lesson.id)
    }
}
