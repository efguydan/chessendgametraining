@testable import Endgames
import CoreGraphics
import Testing

/// The row of moves hides while the sheet with the result lies over a part of it.
struct ResultSheetTests {
    private let sheet = ResultSheetPosition()
    /// The lower edge of the row.
    private let row: CGFloat = 660

    @Test func aSheetCoversWhatReachesUnderIt() {
        #expect(!sheet.covers(row), "there is none yet")
        sheet.rise()
        #expect(!sheet.covers(row), "it is still below the screen")
        sheet.move(to: 610)
        #expect(sheet.covers(row))
        #expect(!sheet.covers(610), "what ends above it is free, as in a tall window")
    }

    @Test func theRowIsFreeWhileTheSheetIsPulledBelowIt() {
        sheet.rise()
        sheet.move(to: 610)
        sheet.move(to: 659)
        #expect(sheet.covers(row), "a part of it is still covered")
        sheet.move(to: 660)
        #expect(!sheet.covers(row))
        sheet.move(to: 610)
        #expect(sheet.covers(row), "the finger let the sheet go back")
    }

    /// The system reports positions until the sheet is gone, and at last the top of the screen.
    @Test(arguments: [610, 876, 0] as [CGFloat])
    func aSheetThatLeavesCoversNothing(position: CGFloat) {
        sheet.rise()
        sheet.move(to: 610)
        sheet.leave()
        #expect(!sheet.isUp)
        sheet.move(to: position)
        #expect(!sheet.covers(row))
    }

    @Test func theNextSheetStartsBelowTheScreen() {
        sheet.rise()
        sheet.leave()
        sheet.move(to: 0)
        sheet.rise()
        #expect(sheet.isUp)
        #expect(!sheet.covers(row))
    }
}
