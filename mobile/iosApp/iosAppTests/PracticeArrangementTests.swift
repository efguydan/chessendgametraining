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

    /// An open iPhone Duo on its side keeps 84 points for its bar. How much it keeps above and below may still differ.
    @Test(arguments: [575.0, 553.0]) func controlsBesideTheBoardHaveRoom(height: CGFloat) {
        let bar = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 84)
        let sides = PracticeLayout.Sides(viewport: CGSize(width: 867, height: height), safeArea: bar)
        #expect(sides.column == 280)
        // The fold is in the middle of the display, and close to the edge between the last two files.
        let edge = sides.boardX + sides.board * 7 / 8
        #expect(abs(edge - 951 / 2) < 2)
    }

    @Test(arguments: [
        // iPads on their side: mini, 9th generation, 11 and 13 inches. The board is as before.
        (CGSize(width: 1158, height: 650), 614.0, 420.0),
        (CGSize(width: 1080, height: 736), 669.6, 338.4),
        (CGSize(width: 1210, height: 748), 712.0, 420.0),
        (CGSize(width: 1376, height: 946), 853.1, 420.0),
        // Small windows on an iPad. The board keeps half the width.
        (CGSize(width: 900, height: 640), 548.0, 280.0),
        (CGSize(width: 640, height: 560), 320.0, 248.0)
    ])
    func controlsOnlyTakeWhatTheyNeed(viewport: CGSize, board: CGFloat, column: CGFloat) {
        let sides = PracticeLayout.Sides(viewport: viewport)
        #expect(abs(sides.board - board) < 0.1)
        #expect(abs(sides.column - column) < 0.1)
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
