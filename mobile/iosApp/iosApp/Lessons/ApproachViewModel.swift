import Combine
@preconcurrency import EndgameCore
import Observation

/// Shows how to approach a subcategory, and steps through the example.
///
/// An `ObservableObject` only so that `@StateObject` makes it once. The changes come from `@Observable`.
@Observable
final class ApproachViewModel: ObservableObject {
    private(set) var state: ApproachScreenState
    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let subcategory: SubcategoryId
    @ObservationIgnored private let game: PositionId?
    @ObservationIgnored private let approach: Approach
    @ObservationIgnored private var line: LessonLine?
    @ObservationIgnored private var open: Set<ApproachStepSummary.ID> = []

    /// - Parameter game: The position of the game that the page covers, if it was opened from one.
    init(services: AppServices, subcategory: SubcategoryId, game: PositionId?) {
        guard let approach = services.graph.approachCatalog.approach(to: subcategory) else {
            fatalError("Nothing to say about \(subcategory)")
        }
        self.services = services
        self.subcategory = subcategory
        self.game = game
        self.approach = approach
        if case .shortLesson(let lesson) = onEnum(of: approach) {
            line = LessonLine(
                start: lesson.example.start, startMarks: lesson.example.startMarks, steps: lesson.example.line,
                introduction: ApproachPresentation.introduction(to: lesson.example)
            )
        }
        state = ApproachScreenState(
            title: services.graph.positionCatalog.subcategory(at: subcategory).name,
            main: .play(PositionId(category: subcategory.category, subcategory: subcategory.subcategory, index: 0))
        )
        refresh()
    }

    /// Follows the progress until the task is cancelled.
    func observe() async {
        for await _ in services.graph.progressRepository.progress { refresh() }
    }

    func send(_ action: ApproachAction) {
        switch action {
        case .step(let step):
            guard line?.go(step) == true else { return }
            refresh()
            services.feedback.play(.pickUp)
            if let note = state.text?.line.note { services.feedback.announce(note.spoken) }
        case .toggle(let step):
            open.formSymmetricDifference([step])
            refresh()
        // `route(for:)` has them.
        case .openLesson, .main: break
        }
    }

    /// Where an action leads. `nil` when it stays on this screen, or goes back to the game below it.
    func route(for action: ApproachAction) -> Route? {
        switch action {
        case .step, .toggle: nil
        case .openLesson(let id): .lesson(id)
        case .main:
            switch state.main {
            case .play(let position): .practice(.position(position))
            case .goBack: nil
            }
        }
    }

    private func refresh() {
        let progress = services.graph.progressRepository.progress.value
        var next = state
        switch onEnum(of: approach) {
        case .shortLesson(let lesson):
            next.text = line.map {
                ApproachPresentation.text(of: lesson, line: $0.state, open: open, progress: progress)
            }
            next.classicLessons = lesson.classicLessons.map { ApproachPresentation.links($0, progress: progress) }
        case .classicLessons(let classic):
            next.classicLessons = ApproachPresentation.links(classic.links, progress: progress)
        }
        next.main = game.map(ApproachMainStep.goBack)
            ?? .play(services.graph.positionCatalog.positionToPlay(in: subcategory, progress: progress))
        if next != state { state = next }
    }
}
