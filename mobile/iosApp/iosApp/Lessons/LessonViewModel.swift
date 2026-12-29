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
    @ObservationIgnored private var line: LessonLine

    init(services: AppServices, lesson id: String) {
        self.services = services
        let lesson = services.graph.lessonCatalog[id]
        self.lesson = lesson
        line = LessonLine(
            start: lesson.start, startMarks: lesson.startMarks, steps: lesson.line, introduction: lesson.idea
        )
        let progress = services.graph.progressRepository.progress.value
        state = LessonScreenState(
            title: lesson.name,
            otherNames: LessonPresentation.otherNames(of: lesson),
            paragraphs: lesson.paragraphs,
            mistake: LessonPresentation.mistake(lesson.mistake),
            aiNote: LessonPresentation.aiNote,
            line: line.state,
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
        case .step(let step):
            guard line.go(step) else { return }
            refresh()
            services.feedback.play(.pickUp)
            services.feedback.announce(state.line.note.spoken)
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

    private func refresh() {
        let progress = services.graph.progressRepository.progress.value
        var next = state
        next.line = line.state
        next.positions = LessonPresentation.positions(of: lesson, progress: progress)
        next.main = main(progress)
        if next != state { state = next }
    }

    private func main(_ progress: PlayerProgress) -> LessonMainStep {
        if let unsolved = progress.firstUnsolvedPosition(in: lesson) { return .position(Int(unsolved.index)) }
        let next = services.graph.lessonCatalog.unfinishedLesson(after: lesson, progress: progress)
        return next.map { .nextLesson($0.id) } ?? .position(0)
    }
}
