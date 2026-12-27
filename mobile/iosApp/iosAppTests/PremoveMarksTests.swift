@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct PremoveMarksTests {
    private let king = Piece(kind: .king, side: .white)
    private let rook = Piece(kind: .rook, side: .white)

    private func premove(_ from: String, _ to: String, _ piece: Piece, rookMove: Move? = nil) -> Premove {
        Premove(
            id: 0, move: Move(from: Square(from), to: Square(to), promotion: nil), piece: piece, rookMove: rookMove,
            san: ""
        )
    }

    private func marks(_ fen: String, _ premoves: [Premove]) throws -> PremoveMarks {
        PremoveMarks(premoves, on: try Board(fen: fen))
    }

    private let rookEnding = "5r2/8/2k5/8/5P2/6K1/8/3R4 b - - 0 1"

    @Test func aPlannedPathStartsWhereThePieceStands() throws {
        let marks = try marks(
            rookEnding, [premove("g3", "f3", king), premove("f3", "g4", king), premove("d1", "d5", rook)]
        )
        #expect(Set(marks.starts) == [Square("g3"), Square("d1")])
        #expect(Set(marks.targets.map(\.square)) == [Square("f3"), Square("g4"), Square("d5")])
        #expect(marks.target(at: Square("g4"))?.arrivals.map(\.number) == [2])
        #expect(marks.target(at: Square("d5"))?.ghost == rook)
        #expect(marks.target(at: Square("a1")) == nil)
    }

    @Test func aPieceThatComesBackNeedsNoGhost() throws {
        let marks = try marks(rookEnding, [premove("g3", "f3", king), premove("f3", "g3", king)])
        let home = try #require(marks.target(at: Square("g3")))
        #expect(home.ghost == nil)
        #expect(!home.isShared)
        #expect(marks.target(at: Square("f3"))?.ghost == king)
    }

    @Test func aGhostMakesRoomForThePieceThatStandsThere() throws {
        let marks = try marks(
            rookEnding, [premove("g3", "f4", king), premove("d1", "f1", rook), premove("f1", "f4", rook)]
        )
        let shared = try #require(marks.target(at: Square("f4")))
        #expect(shared.isShared)
        #expect(shared.arrivals.map(\.number) == [1, 3])
        #expect(shared.ghost == rook)
        #expect(marks.target(at: Square("f1"))?.isShared == false)
    }

    @Test func aCapturedPieceHasNoStart() throws {
        let marks = try marks("8/8/2k5/8/5P2/6K1/8/3r4 w - - 0 2", [premove("d1", "d5", rook)])
        #expect(marks.starts.isEmpty)
        #expect(marks.targets.count == 1)
    }

    @Test func castlingShowsTheRookToo() throws {
        let rookMove = Move(from: Square("h1"), to: Square("f1"), promotion: nil)
        let marks = try marks("4k3/8/8/8/8/8/8/4K2R b K - 0 1", [premove("e1", "g1", king, rookMove: rookMove)])
        #expect(Set(marks.starts) == [Square("e1"), Square("h1")])
        #expect(marks.target(at: Square("f1"))?.ghost == rook)
        #expect(marks.target(at: Square("g1"))?.ghost == king)
    }
}
