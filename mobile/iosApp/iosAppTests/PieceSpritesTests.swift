@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct PieceSpritesTests {
    /// Which sprite stands on each square.
    private func places(_ sprites: PieceSprites) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: sprites.all.map { ($0.square.name, $0.id) })
    }

    private func follow(_ before: String, _ after: String) throws -> (before: [String: Int], after: [String: Int]) {
        var sprites = PieceSprites(try Board(fen: before))
        let old = places(sprites)
        sprites.update(to: try Board(fen: after))
        #expect(Set(sprites.all.map(\.id)).count == sprites.all.count)
        return (old, places(sprites))
    }

    @Test func aMoveKeepsThePiece() throws {
        let (before, after) = try follow("4k3/8/8/8/8/8/8/R3K2R w - - 0 1", "4k3/8/8/8/8/8/8/3RK2R b - - 1 1")
        #expect(after["d1"] == before["a1"])
        #expect(after["h1"] == before["h1"])
    }

    @Test func aCaptureRemovesTheTakenPieceAndTakingItBackAddsOne() throws {
        let full = "4k3/8/8/3p4/8/8/8/3RK3 w - - 0 1"
        let taken = "4k3/8/8/3R4/8/8/8/4K3 b - - 0 1"
        let forward = try follow(full, taken)
        #expect(forward.after["d5"] == forward.before["d1"])
        #expect(forward.after.count == 3)

        let back = try follow(taken, full)
        #expect(back.after["d1"] == back.before["d5"])
        #expect(!back.before.values.contains(try #require(back.after["d5"])))
    }

    @Test func aPromotionKeepsThePawnInBothDirections() throws {
        let pawn = "3r2k1/4P3/8/8/8/8/8/4K3 w - - 0 1"
        let queen = "3Q2k1/8/8/8/8/8/8/4K3 b - - 0 1"
        let forward = try follow(pawn, queen)
        #expect(forward.after["d8"] == forward.before["e7"])
        let back = try follow(queen, pawn)
        #expect(back.after["e7"] == back.before["d8"])
    }

    @Test func castlingMovesBothPieces() throws {
        let (before, after) = try follow("4k3/8/8/8/8/8/8/4K2R w K - 0 1", "4k3/8/8/8/8/8/8/5RK1 b - - 1 1")
        #expect(after["g1"] == before["e1"])
        #expect(after["f1"] == before["h1"])
    }

    @Test func aNewPositionHasNewPieces() throws {
        var sprites = PieceSprites(try Board(fen: "4k3/8/8/8/8/8/8/4K3 w - - 0 1"))
        let old = Set(sprites.all.map(\.id))
        sprites.replace(with: try Board(fen: "4k3/8/8/8/8/8/8/4K3 w - - 0 1"))
        #expect(old.isDisjoint(with: sprites.all.map(\.id)))
    }
}
