@testable import Endgames
import SwiftUI
import Testing

struct LessonArrangementTests {
    @Test(arguments: [
        // iPhones: SE and 18 Pro, upright and on the side.
        (CGSize(width: 375, height: 593), LessonArrangement.page),
        (CGSize(width: 402, height: 724), .page),
        (CGSize(width: 667, height: 297), .columns),
        (CGSize(width: 750, height: 327), .columns),
        // iPads: mini and 13 inches.
        (CGSize(width: 756, height: 1052), .page),
        (CGSize(width: 1158, height: 650), .columns),
        (CGSize(width: 1376, height: 946), .columns),
        // An iPhone Duo: closed and upright, open and upright.
        (CGSize(width: 382, height: 562), .page),
        (CGSize(width: 669, height: 849), .page),
        // Nearly square windows, where a page has the larger board.
        (CGSize(width: 640, height: 560), .page),
        (CGSize(width: 700, height: 640), .page)
    ])
    func followsTheSpace(size: CGSize, expected: LessonArrangement) {
        #expect(LessonArrangement(size) == expected)
    }

    /// An iPhone Duo on its side, closed and open. Its bar is on one side.
    @Test(arguments: [(CGSize(width: 594, height: 350), 334.0, 232.0), (CGSize(width: 867, height: 575), 515.0, 280.0)])
    func usesTheWidthOfAnIPhoneDuo(viewport: CGSize, board: CGFloat, column: CGFloat) {
        for (leading, trailing) in [(84.0, 0.0), (0, 84)] {
            let bar = EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
            #expect(LessonArrangement(viewport, safeArea: bar) == .columns)
            #expect(LessonArrangement(viewport, safeArea: bar, textSize: .accessibility3) == .columns)
            #expect(LessonArrangement(viewport, safeArea: bar, textSize: .accessibility4) == .page)
            let sides = PracticeLayout.Sides(viewport: viewport, safeArea: bar)
            #expect(sides.board == board)
            #expect(sides.column == column)
            #expect(board > LessonPageSizes(viewport: viewport).board)
            // The text begins and ends with the board, as the controls do in practice.
            #expect(sides.lessonTop == sides.boardTop)
            #expect(sides.lessonTop + board + sides.lessonBottom(in: viewport.height) == viewport.height)
        }
    }

    /// An iPad mini on its side.
    @Test func aWideColumnUsesTheWholeHeight() {
        let viewport = CGSize(width: 1158, height: 650)
        let sides = PracticeLayout.Sides(viewport: viewport)
        #expect(sides.lessonTop == Spacing.medium)
        #expect(sides.lessonBottom(in: viewport.height) == Spacing.extraLarge)
    }
}
