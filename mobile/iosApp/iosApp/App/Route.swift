/// Where the player can go from Home.
enum Route: Hashable {
    /// A category by its place in the catalogue.
    case category(Int)
    /// The list of lessons.
    case lessons
    /// A lesson by its id.
    case lesson(String)
    case practice(PracticeStart)
    case settings
}

extension [Route] {
    /// The way to another screen. A lesson takes the place of whatever is above the list, so going back leads there and
    /// not through every lesson before.
    func opening(_ route: Route) -> [Route] {
        switch route {
        case .lessons: [.lessons]
        case .lesson: [.lessons, route]
        case .category, .practice, .settings: self + [route]
        }
    }
}
