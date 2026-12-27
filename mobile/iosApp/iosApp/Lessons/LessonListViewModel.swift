import Combine
@preconcurrency import EndgameCore
import Observation

/// Shows every lesson with the player's progress.
///
/// An `ObservableObject` only so that `@StateObject` makes it once. The changes come from `@Observable`.
@Observable
final class LessonListViewModel: ObservableObject {
    private(set) var state: LessonListScreenState
    @ObservationIgnored private let services: AppServices

    init(services: AppServices) {
        self.services = services
        state = Self.state(services)
    }

    /// Follows the progress until the task is cancelled.
    func observe() async {
        for await _ in services.graph.progressRepository.progress {
            let next = Self.state(services)
            if next != state { state = next }
        }
    }

    private static func state(_ services: AppServices) -> LessonListScreenState {
        LessonListScreenState(groups: LessonPresentation.groups(
            of: services.graph.lessonCatalog, progress: services.graph.progressRepository.progress.value
        ))
    }
}
