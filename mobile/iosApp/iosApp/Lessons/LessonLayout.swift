import SwiftUI

/// Where the parts of a lesson go, decided by the space there is and not by the device.
nonisolated enum LessonArrangement: Equatable {
    /// Everything below each other, in one column that is narrow enough to read.
    case page
    /// The board on one side, and everything else on the other.
    case columns

    /// The text goes beside the board where the board is then no smaller, and the lines are long enough to read. Long
    /// words need more for the two largest sizes of text.
    init(_ size: CGSize, safeArea: EdgeInsets = EdgeInsets(), textSize: DynamicTypeSize = .large) {
        let sides = PracticeLayout.Sides(viewport: size, safeArea: safeArea)
        let isReadable = sides.column >= (textSize < .accessibility4 ? 220 : 300)
        self = PracticeArrangement(size) == .wide && isReadable && sides.board >= LessonPageSizes(viewport: size).board
            ? .columns : .page
    }
}

/// Where the text of a lesson begins and ends beside its board. A narrow column does both with the board, as in
/// practice. A wider one uses the whole height.
nonisolated extension PracticeLayout.Sides {
    private var endsWithBoard: Bool { column < 300 }

    var lessonTop: CGFloat { endsWithBoard ? boardTop : top }

    /// The space below the column.
    func lessonBottom(in height: CGFloat) -> CGFloat {
        endsWithBoard ? height - boardTop - board : bottom
    }
}

/// How wide everything is in a lesson with one column.
nonisolated struct LessonPageSizes {
    let isPhone: Bool
    let width: CGFloat
    /// Between an edge of the screen and the text. An iPad has more than that beside the column already.
    var margin: CGFloat { isPhone ? Spacing.large : 0 }
    /// The board reaches both edges of the screen.
    let fillsWidth: Bool
    let board: CGFloat

    init(viewport: CGSize) {
        // On an iPad the column has its own width, and the board rounded corners as in practice.
        isPhone = PracticeArrangement(viewport) == .phone
        width = isPhone ? viewport.width : min(600, viewport.width - 2 * Spacing.large)
        // The line, its note and the button need 216 below the board. A low window gets a smaller board for that.
        let room = viewport.height - 216
        fillsWidth = isPhone && room >= width
        board = fillsWidth ? width : min(width, max(160, room - Spacing.medium))
    }
}
