@testable import Endgames
import SwiftUI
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

    /// A closed iPhone Duo on its side, turned either way. Its bar takes the other side.
    @Test(arguments: [(87.0, 0.0), (0.0, 87.0)])
    func keepsAwayFromAnEdgeWithoutSafeArea(leading: CGFloat, trailing: CGFloat) {
        let viewport = CGSize(width: 591, height: 350)
        let sides = PracticeLayout.Sides(
            viewport: viewport, safeArea: EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
        )
        #expect(sides.boardX == (leading == 0 ? Spacing.medium : 0))
        #expect(viewport.width - sides.columnX - sides.column == (trailing == 0 ? Spacing.medium : 0))
        // The controls are as wide as without the margin.
        #expect(sides.column == PracticeLayout.Sides(viewport: viewport).column)
    }

    /// Other iPhones have the same on both sides, with or without a safe area.
    @Test(arguments: [0.0, 62.0])
    func usesTheWholeWidthOtherwise(inset: CGFloat) {
        let viewport = CGSize(width: 667, height: 350)
        let sides = PracticeLayout.Sides(
            viewport: viewport, safeArea: EdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset)
        )
        #expect(sides.boardX == 0)
        #expect(sides.columnX + sides.column == viewport.width)
    }
}
