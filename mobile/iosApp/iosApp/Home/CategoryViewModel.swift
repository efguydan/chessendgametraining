import Combine
@preconcurrency import EndgameCore
import Observation

/// Shows one category with the player's progress, starting where they were last.
///
/// An `ObservableObject` only so that `@StateObject` makes it once. The changes come from `@Observable`.
@Observable
final class CategoryViewModel: ObservableObject {
    private(set) var state: CategoryScreenState
    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let category: Int

    init(services: AppServices, category: Int) {
        self.services = services
        self.category = category
        let shared = services.graph.positionCatalog.categories[category]
        let progress = services.graph.progressRepository.progress.value
        let subcategories = BrowsePresentation.subcategories(of: shared, progress: progress)
        let last = Self.lastOpened(in: category, services)
        state = CategoryScreenState(
            title: BrowsePresentation.name(of: shared),
            subcategories: subcategories,
            chosen: BrowsePresentation.subcategoryToOpen(last: last?.subcategory, in: subcategories),
            isOpen: true,
            cells: [],
            lastOpened: last
        )
        update()
    }

    /// Follows the progress until the task is cancelled. Run it whenever the screen appears, because the last position
    /// changes only while a game covers it.
    func observe() async {
        for await _ in services.graph.progressRepository.progress {
            update()
        }
    }

    func send(_ action: CategoryAction) {
        switch action {
        case .toggle(let subcategory):
            update {
                $0.isOpen = subcategory != $0.chosen || !$0.isOpen
                $0.chosen = subcategory
            }
        case .choose(let subcategory):
            update {
                $0.isOpen = true
                $0.chosen = subcategory
            }
        }
    }

    func route(for cell: PositionCell.ID) -> Route {
        .practice(.position(PositionId(
            category: Int32(category), subcategory: Int32(cell.subcategory), index: Int32(cell.index)
        )))
    }

    /// Where the row above the positions leads. `nil` when there is none.
    var approach: Route? { ApproachPresentation.route(to: id(of: state.chosen), in: services.graph.approachCatalog) }

    private func id(of subcategory: Int) -> SubcategoryId {
        SubcategoryId(category: Int32(category), subcategory: Int32(subcategory))
    }

    private func update(_ change: (inout CategoryScreenState) -> Void = { _ in }) {
        let shared = services.graph.positionCatalog.categories[category]
        let progress = services.graph.progressRepository.progress.value
        var next = state
        change(&next)
        let last = Self.lastOpened(in: category, services)
        if let last, last != state.lastOpened {
            // The player went on to other positions from inside a game.
            next.chosen = last.subcategory
            next.isOpen = true
        }
        next.lastOpened = last
        next.subcategories = BrowsePresentation.subcategories(of: shared, progress: progress)
        next.approach = ApproachPresentation.row(for: id(of: next.chosen), in: services.graph)
        next.cells = BrowsePresentation.cells(
            of: shared.subcategories[next.chosen], id: next.chosen, progress: progress,
            last: last?.subcategory == next.chosen ? last?.index : nil
        )
        if next != state { state = next }
    }

    private static func lastOpened(in category: Int, _ services: AppServices) -> PositionCell.ID? {
        services.lastPositions.latest(in: category).map {
            PositionCell.ID(subcategory: Int($0.subcategory), index: Int($0.index))
        }
    }
}
