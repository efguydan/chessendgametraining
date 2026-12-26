@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct BrowsePresentationTests {
    private func category(_ name: String) -> EndgameCategory { EndgameCategory(name: name, subcategories: []) }

    @Test(arguments: [
        ("Basic", "Basic", [PieceKind.king]),
        ("Pawn", "Pawn", [.pawn]),
        ("Bishop", "Bishop", [.bishop]),
        ("Knight", "Knight", [.knight]),
        ("Knight-Bishop", "Knight and Bishop", [.knight, .bishop]),
        ("Rook-Pawn", "Rook and Pawn", [.rook, .pawn]),
        ("Rook-Pieces", "Rook and Pieces", [.rook, .knight]),
        ("Queen", "Queen", [.queen])
    ])
    func categoriesHaveANameAndPieces(upstream: String, name: String, pieces: [PieceKind]) {
        #expect(BrowsePresentation.name(of: category(upstream)) == name)
        #expect(BrowsePresentation.pieces(of: category(upstream)).map(\.kind) == pieces)
    }

    @Test func theFirstUnfinishedSubcategoryOpensUnlessThePlayerWasSomewhere() {
        func subcategories(_ solved: Int...) -> [SubcategorySummary] {
            solved.enumerated().map { SubcategorySummary(id: $0, name: "", solved: $1, total: 5) }
        }
        #expect(BrowsePresentation.subcategoryToOpen(last: nil, in: subcategories(0, 0, 0)) == 0)
        #expect(BrowsePresentation.subcategoryToOpen(last: nil, in: subcategories(5, 5, 4)) == 2)
        #expect(BrowsePresentation.subcategoryToOpen(last: 1, in: subcategories(5, 5, 4)) == 1)
        #expect(BrowsePresentation.subcategoryToOpen(last: nil, in: subcategories(5, 5, 5)) == 0)
    }

    @Test func resultsCountInMovesForWinsOnly() {
        #expect(BrowsePresentation.result(nil, goal: .checkmate) == .untouched)
        #expect(BrowsePresentation.result(Attempt.Failed.shared, goal: .checkmate) == .missed)
        #expect(BrowsePresentation.result(Attempt.Solved(halfMoves: 71), goal: .checkmate) == .solved(moves: 36))
        #expect(BrowsePresentation.result(Attempt.Solved(halfMoves: 71), goal: .draw) == .solved(moves: nil))
    }

    @Test(arguments: [
        (PositionCell.Result.untouched, false, nil, "Position 3, not tried yet"),
        (.untouched, true, nil, "Position 3, last opened, not tried yet"),
        (.missed, false, "retry", "Position 3, missed, try again"),
        (.solved(moves: 36), false, "in 36", "Position 3, solved in 36 moves"),
        (.solved(moves: 1), true, "in 1", "Position 3, last opened, solved in 1 move"),
        (.solved(moves: nil), false, nil, "Position 3, solved")
    ])
    func aCellSaysWhatItIs(result: PositionCell.Result, isLast: Bool, note: String?, spoken: String) {
        let cell = PositionCell(id: .init(subcategory: 0, index: 2), result: result, isLastOpened: isLast)
        #expect(BrowsePresentation.note(for: result) == note)
        #expect(BrowsePresentation.spoken(cell) == spoken)
    }

    @Test func labelsMakeSenseOnTheirOwn() {
        let subcategory = SubcategorySummary(id: 0, name: "Rook vs Pawn", solved: 48, total: 61)
        #expect(BrowsePresentation.spoken(subcategory) == "Rook vs Pawn, 48 of 61 solved")
        let category = CategorySummary(id: 5, name: "Rook and Pawn", pieces: [], solved: 96, total: 577)
        #expect(BrowsePresentation.spoken(category) == "Rook and Pawn, 96 of 577 solved")
        #expect(category.fraction == 96.0 / 577)
    }
}
