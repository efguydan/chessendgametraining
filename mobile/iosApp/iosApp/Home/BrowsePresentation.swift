@preconcurrency import EndgameCore
import Foundation

/// Puts the catalogue and the player's progress into words and numbers for Home and the categories.
/// It keeps no state, so every wording can be tested.
enum BrowsePresentation {
    /// Moves to mate that there are puzzles for.
    static let puzzles = Array(1...10)

    // MARK: Categories

    static func categories(of catalog: PositionCatalog, progress: PlayerProgress) -> [CategorySummary] {
        catalog.categories.enumerated().map { summary(of: $1, id: $0, progress: progress) }
    }

    static func summary(of category: EndgameCategory, id: Int, progress: PlayerProgress) -> CategorySummary {
        CategorySummary(
            id: id,
            name: name(of: category),
            pieces: pieces(of: category),
            solved: Int(progress.solvedCount(in: category)),
            total: category.subcategories.reduce(0) { $0 + $1.games.count }
        )
    }

    /// Upstream's "Rook-Pawn" as a person would say it.
    static func name(of category: EndgameCategory) -> String {
        category.name.replacingOccurrences(of: "-", with: " and ")
    }

    /// The pieces that stand for a category.
    static func pieces(of category: EndgameCategory) -> [Piece] {
        category.name.split(separator: "-").map { word in
            let kind: PieceKind = switch word {
            case "Pawn": .pawn
            case "Knight", "Pieces": .knight
            case "Bishop": .bishop
            case "Rook": .rook
            case "Queen": .queen
            default: .king
            }
            return Piece(kind: kind, side: .white)
        }
    }

    static func solved(_ count: Int, of total: Int) -> String {
        "\(number(count)) of \(number(total)) solved"
    }

    /// Written as in English, like the words around it, whatever the player's region.
    private static func number(_ count: Int) -> String {
        count.formatted(.number.locale(Locale(identifier: "en")))
    }

    static func spoken(_ category: CategorySummary) -> String {
        "\(category.name), \(solved(category.solved, of: category.total))"
    }

    // MARK: The next position

    /// - Parameter last: `nil` when the player has not opened a position yet.
    static func next(after last: PositionId?, in catalog: PositionCatalog) -> NextPosition {
        let id = last ?? PositionId(category: 0, subcategory: 0, index: 0)
        let position = catalog.position(at: id)
        let subcategory = catalog.categories[Int(id.category)].subcategories[Int(id.subcategory)]
        // Every position in the catalogue is legal, which a test of the shared code checks.
        guard let board = try? Board(fen: position.fen) else { fatalError("Not a position: \(position.fen)") }

        let goal = "\(board.sideToMove.name) to \(position.goal == .checkmate ? "win" : "draw")"
        return NextPosition(
            id: id,
            title: last == nil ? "Your first endgame" : subcategory.name,
            detail: last == nil ? "\(subcategory.name), \(goal)" : "Position \(id.index + 1), \(goal)",
            action: last == nil ? "Start" : "Continue",
            board: BoardContent(still: board, isFlipped: board.sideToMove == .black)
        )
    }

    static func spoken(_ next: NextPosition) -> String { "\(next.action). \(next.title). \(next.detail)" }

    // MARK: Subcategories

    static func subcategories(of category: EndgameCategory, progress: PlayerProgress) -> [SubcategorySummary] {
        category.subcategories.enumerated().map { index, subcategory in
            SubcategorySummary(
                id: index,
                name: subcategory.name,
                solved: Int(progress.solvedCount(in: subcategory)),
                total: subcategory.games.count
            )
        }
    }

    /// Where the player was last, otherwise the first one with something left to solve.
    static func subcategoryToOpen(last: Int?, in subcategories: [SubcategorySummary]) -> Int {
        last ?? subcategories.first { $0.solved < $0.total }?.id ?? 0
    }

    static func spoken(_ subcategory: SubcategorySummary) -> String {
        "\(subcategory.name), \(solved(subcategory.solved, of: subcategory.total))"
    }

    // MARK: Positions

    /// - Parameter last: The position the player opened last, if it is in this subcategory.
    static func cells(
        of subcategory: EndgameSubcategory, id: Int, progress: PlayerProgress, last: Int?
    ) -> [PositionCell] {
        subcategory.games.enumerated().map { index, position in
            PositionCell(
                id: .init(subcategory: id, index: index),
                result: result(progress.attempt(at: position.fen), goal: position.goal),
                isLastOpened: index == last
            )
        }
    }

    static func result(_ attempt: Attempt?, goal: Goal) -> PositionCell.Result {
        switch attempt.map(onEnum(of:)) {
        case nil: .untouched
        case .failed: .missed
        // How long a draw took says nothing about how good it was.
        case .solved(let solved):
            .solved(moves: goal == .checkmate ? PracticePresentation.fullMoves(solved.halfMoves) : nil)
        }
    }

    static func note(for result: PositionCell.Result) -> String? {
        switch result {
        case .untouched, .solved(moves: nil): nil
        case .missed: "retry"
        case .solved(let moves?): "in \(moves)"
        }
    }

    static func spoken(_ cell: PositionCell) -> String {
        let result = switch cell.result {
        case .untouched: "not tried yet"
        case .missed: "missed, try again"
        case .solved(moves: nil): "solved"
        case .solved(let moves?): "solved in \(PracticePresentation.moves(moves))"
        }
        return "Position \(cell.id.index + 1), \(cell.isLastOpened ? "last opened, " : "")\(result)"
    }
}
