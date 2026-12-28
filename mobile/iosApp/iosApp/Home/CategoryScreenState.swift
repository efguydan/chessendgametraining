@preconcurrency import EndgameCore

/// Everything a category's screen draws.
struct CategoryScreenState: Equatable {
    var title: String
    var subcategories: [SubcategorySummary]
    /// The subcategory whose positions are shown.
    var chosen: Int
    /// Where the list opens in place, the chosen subcategory can be closed. Beside the list it always shows.
    var isOpen: Bool
    /// The row above the positions of the chosen subcategory. `nil` when the app has nothing to say about them.
    var approach: ApproachRowSummary?
    /// The positions of the chosen subcategory.
    var cells: [PositionCell]
    /// The position the player opened last in this category.
    var lastOpened: PositionCell.ID?
}

struct SubcategorySummary: Identifiable, Equatable {
    /// The subcategory's place in its category.
    let id: Int
    var name: String
    var solved: Int
    var total: Int

    var fraction: Double { total == 0 ? 0 : Double(solved) / Double(total) }
}

/// One position in the grid.
struct PositionCell: Identifiable, Equatable {
    struct ID: Hashable {
        let subcategory: Int
        let index: Int
    }

    enum Result: Equatable {
        case untouched
        case missed
        /// With the player's best result, where fewer moves are better.
        case solved(moves: Int?)
    }

    let id: ID
    var result: Result
    var isLastOpened: Bool
}

enum CategoryAction: Equatable {
    /// Opens a subcategory, or closes it when it is open.
    case toggle(Int)
    /// Shows a subcategory, whether or not it is shown already.
    case choose(Int)
}
