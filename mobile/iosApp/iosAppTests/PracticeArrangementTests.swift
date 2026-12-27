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
}
