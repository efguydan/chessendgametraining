/// Where the player can go from Home.
enum Route: Hashable {
    /// A category by its place in the catalogue.
    case category(Int)
    case practice(PracticeStart)
    case settings
}
