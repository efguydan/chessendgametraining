import Combine
@preconcurrency import EndgameCore
import Observation

/// Puts the catalogue, the lessons, the player's progress and their last position on Home.
///
/// An `ObservableObject` only so that `@StateObject` makes it once. The changes come from `@Observable`.
@Observable
final class HomeViewModel: ObservableObject {
    private(set) var state: HomeScreenState
    @ObservationIgnored private let services: AppServices

    init(services: AppServices) {
        self.services = services
        state = Self.state(services)
    }

    /// Follows the progress until the task is cancelled. Run it whenever Home appears, because the last position
    /// changes only while another screen covers it.
    func observe() async {
        for await _ in services.graph.progressRepository.progress {
            let next = Self.state(services)
            if next != state { state = next }
        }
    }

    /// Where an action leads. `nil` when there is nothing to open.
    func route(for action: HomeAction) -> Route? {
        let catalog = services.graph.positionCatalog
        switch action {
        case .openNext:
            return .practice(.position(state.next.id))
        case .openLessons:
            return .lessons
        case .openCategory(let category):
            return .category(category)
        case .random:
            return catalog.randomPosition().map { .practice(.position($0)) }
        case .puzzle(let mateIn):
            return catalog.randomMatePuzzle(mateIn: Int32(mateIn)).map {
                .practice(.matePuzzle(fen: $0, mateIn: mateIn))
            }
        case .settings:
            return .settings
        }
    }

    private static func state(_ services: AppServices) -> HomeScreenState {
        let catalog = services.graph.positionCatalog
        let progress = services.graph.progressRepository.progress.value
        return HomeScreenState(
            next: BrowsePresentation.next(after: services.lastPositions.latest, in: catalog),
            lessons: LessonPresentation.summary(of: services.graph.lessonCatalog, progress: progress),
            categories: BrowsePresentation.categories(of: catalog, progress: progress),
            puzzles: BrowsePresentation.puzzles
        )
    }
}
