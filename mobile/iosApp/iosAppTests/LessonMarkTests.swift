@testable import Endgames
@preconcurrency import EndgameCore
import SwiftUI
import Testing

/// Draws on a board with squares of 100 points.
struct LessonMarkTests {
    private let board = CGRect(x: 0, y: 0, width: 800, height: 800)

    private func geometry(forBlack isFlipped: Bool = false) -> BoardGeometry {
        BoardGeometry(side: board.width, isFlipped: isFlipped)
    }

    private func isClose(_ rect: CGRect, _ other: CGRect) -> Bool {
        abs(rect.minX - other.minX) < 0.5 && abs(rect.minY - other.minY) < 0.5
            && abs(rect.maxX - other.maxX) < 0.5 && abs(rect.maxY - other.maxY) < 0.5
    }

    // MARK: Areas

    @Test func anAreaIsTheSameFromAnyTwoCorners() {
        let expected = CGRect(x: 0, y: 3, width: 5, height: 5)
        for (corner, opposite) in [("a5", "e1"), ("e1", "a5"), ("a1", "e5"), ("e5", "a1")] {
            let area = LessonArea(corner: Square(corner), opposite: Square(opposite))
            #expect(geometry().rect(area) == expected)
            #expect(geometry(forBlack: true).rect(area) == CGRect(x: 3, y: 0, width: 5, height: 5))
        }
    }

    @Test func theOutlineRunsAlongTheMiddleOfTheLines() {
        let area = CGRect(x: 2, y: 3, width: 3, height: 1)
        let outline = AreaOutline(squares: area).path(in: board)
        let outside = CGRect(x: 196.75, y: 296.75, width: 306.5, height: 106.5)
        #expect(isClose(outline.boundingRect, outside))
        // Nothing in the middle, and the veil fills it.
        #expect(!outline.contains(CGPoint(x: 350, y: 350)))
        let veil = AreaVeil(squares: area).path(in: board)
        #expect(isClose(veil.boundingRect, outside))
        #expect(veil.contains(CGPoint(x: 350, y: 350)))
    }

    @Test func theOutlineIsDashed() {
        let outline = AreaOutline(squares: CGRect(x: 2, y: 3, width: 3, height: 1)).path(in: board)
        // From 8 points after the corner, 22 of ink and 12 of nothing.
        #expect(outline.contains(CGPoint(x: 219, y: 300)))
        #expect(!outline.contains(CGPoint(x: 236, y: 300)))
        #expect(outline.contains(CGPoint(x: 253, y: 300)))
    }

    // MARK: Squares

    /// Which corners of a square have a bracket: top left, top right, bottom left, bottom right.
    private func brackets(_ name: String, forBlack: Bool = false) -> [Bool] {
        let square = geometry(forBlack: forBlack).rect(Square(name))
        var points: [CGPoint] = []
        // Asking the path whether it contains a point gives wrong answers for open lines before iOS 27.
        SquareCorners(square: square).path(in: board).forEach { element in
            switch element {
            case .move(let point), .line(let point), .quadCurve(let point, _), .curve(let point, _, _):
                points.append(point)
            case .closeSubpath: break
            }
        }
        return [(0, 0), (0.5, 0), (0, 0.5), (0.5, 0.5)].map { x, y in
            let quarter = CGRect(x: (square.minX + x) * 100, y: (square.minY + y) * 100, width: 50, height: 50)
            return points.contains(where: quarter.contains)
        }
    }

    @Test func aCornerWithACoordinateStaysFree() {
        #expect(brackets("e5") == [true, true, true, true])
        #expect(brackets("a8") == [false, true, true, true])
        #expect(brackets("c1") == [true, true, true, false])
        #expect(brackets("a1") == [false, true, true, false])
        // From Black's side the coordinates are on the h-file and on the eighth rank.
        #expect(brackets("a8", forBlack: true) == [true, true, true, false])
        #expect(brackets("h3", forBlack: true) == [false, true, true, true])
        #expect(brackets("a1", forBlack: true) == [true, true, true, true])
    }

    // MARK: Arrows

    private func arrow(_ way: String, endsAtPiece: Bool = false, forBlack: Bool = false) -> [CGPoint] {
        let squares = way.split(separator: " ").map { Square(String($0)) }
        return WayArrow(way: squares, endsAtPiece: endsAtPiece, geometry: geometry(forBlack: forBlack)).points
    }

    private func isClose(_ points: [CGPoint], _ expected: [(Double, Double)]) -> Bool {
        points.count == expected.count
            && zip(points, expected).allSatisfy { hypot($0.x - $1.0, $0.y - $1.1) < 0.001 }
    }

    @Test func anArrowStopsBeforeAPiece() {
        // Black's rook on f6 looks at the pawn on a6.
        #expect(isClose(arrow("f6 a6", endsAtPiece: true), [(5.5, 2.5), (0.9, 2.5)]))
        #expect(isClose(arrow("f6 a6", endsAtPiece: true, forBlack: true), [(2.5, 5.5), (7.1, 5.5)]))
    }

    @Test func anArrowEndsInAnEmptySquare() {
        let past = 0.06 / 2.0.squareRoot()
        #expect(isClose(arrow("f6 e5"), [(5.5, 2.5), (4.5 - past, 3.5 + past)]))
        // The tip stays in its square.
        let way = [Square("f6"), Square("e5")]
        let drawn = WayArrow(way: way, endsAtPiece: false, geometry: geometry()).path(in: board)
        #expect(drawn.boundingRect.minX > 400 && drawn.boundingRect.maxY < 400)
    }

    @Test func aWayMayBendAndComeBack() {
        #expect(isClose(arrow("d5 c4 d4 d5"), [(3.5, 3.5), (2.5, 4.5), (3.5, 4.5), (3.5, 3.5)]))
        #expect(isClose(arrow("d5 c4 d4 d5", endsAtPiece: true), [(3.5, 3.5), (2.5, 4.5), (3.5, 4.5), (3.5, 3.9)]))
    }
}
