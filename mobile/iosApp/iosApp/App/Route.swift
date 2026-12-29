@preconcurrency import EndgameCore

/// Where the player can go from Home.
enum Route: Hashable {
    /// A category by its place in the catalogue.
    case category(Int)
    /// The list of lessons.
    case lessons
    /// A lesson by its id.
    case lesson(String)
    /// How to approach a subcategory. Opened from a game, it covers that game, which is at the position `from`.
    case approach(SubcategoryId, from: PositionId? = nil)
    case practice(PracticeStart)
    case settings
}

extension [Route] {
    /// The way to another screen. A lesson takes the place of the one that is open already, and of everything above it,
    /// so going back does not lead through every lesson before. The list of lessons does the same. What is below them
    /// stays, because it can be a game that the player wants to come back to.
    func opening(_ route: Route) -> [Route] {
        let replaced: Int? = switch route {
        case .lessons: firstIndex { $0.isLesson || $0 == .lessons }
        case .lesson: firstIndex(where: \.isLesson)
        case .category, .approach, .practice, .settings: nil
        }
        return prefix(replaced ?? count) + [route]
    }
}

private extension Route {
    var isLesson: Bool {
        if case .lesson = self { true } else { false }
    }
}
