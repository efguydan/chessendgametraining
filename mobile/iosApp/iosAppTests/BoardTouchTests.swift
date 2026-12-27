@testable import Endgames
@preconcurrency import EndgameCore
import CoreGraphics
import Testing

struct BoardTouchTests {
    private func touch(_ square: String, didSelect: Bool = false, isDragging: Bool = false) -> BoardTouch {
        BoardTouch(origin: Square(square), location: .zero, didSelect: didSelect, isDragging: isDragging)
    }

    @Test func aFingerThatStaysOnItsSquareTapsIt() {
        #expect(touch("g5").action(endingOn: Square("g5")) == .tap(Square("g5")))
    }

    @Test func slidingOffTheSquareTakesTheTapBack() {
        #expect(touch("g5").action(endingOn: Square("g4")) == nil)
        #expect(touch("g5").action(endingOn: nil) == nil)
    }

    @Test func aPieceThatWasJustChosenStaysChosen() {
        #expect(touch("c1", didSelect: true).action(endingOn: Square("c1")) == nil)
    }

    @Test func aDraggedPieceIsDropped() {
        let dragged = touch("c1", didSelect: true, isDragging: true)
        #expect(dragged.action(endingOn: Square("g5")) == .drop(from: Square("c1"), to: Square("g5")))
        #expect(dragged.action(endingOn: nil) == .drop(from: Square("c1"), to: nil))
    }
}
