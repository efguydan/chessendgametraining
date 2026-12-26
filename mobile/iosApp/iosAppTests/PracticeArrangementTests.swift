@testable import Endgames
import CoreGraphics
import Testing

struct PracticeArrangementTests {
    @Test(arguments: [
        (CGSize(width: 375, height: 647), PracticeArrangement.phone),
        (CGSize(width: 402, height: 778), .phone),
        // An iPhone on its side.
        (CGSize(width: 750, height: 381), .wide),
        (CGSize(width: 820, height: 1136), .tall),
        (CGSize(width: 1180, height: 776), .wide),
        // A narrow window on an iPad.
        (CGSize(width: 375, height: 1136), .phone)
    ])
    func followsTheSpace(size: CGSize, expected: PracticeArrangement) {
        #expect(PracticeArrangement(size) == expected)
    }

    @Test(arguments: [
        // It goes to the middle of the space.
        (CGFloat(600), CGRect(x: 0, y: 150, width: 400, height: 400)),
        (CGFloat(500), CGRect(x: 0, y: 100, width: 400, height: 400)),
        // The board has to become smaller too.
        (CGFloat(400), CGRect(x: 50, y: 100, width: 300, height: 300)),
        // The result covers nearly everything.
        (CGFloat(150), CGRect(x: 100, y: 100, width: 200, height: 200))
    ])
    func theBoardMovesOutFromUnderTheResult(bottom: CGFloat, expected: CGRect) {
        let board = CGRect(x: 0, y: 200, width: 400, height: 400)
        #expect(PracticeLayout.uncovered(board, top: 100, bottom: bottom) == expected)
    }
}
