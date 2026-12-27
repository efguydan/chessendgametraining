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

    // MARK: The drawn board

    /// The red, green, blue and alpha of every pixel, row by row from the top. A square has 50 pixels to a side.
    private func pixels(of content: BoardContent) throws -> [UInt8] {
        let picture = BoardPicture(content: content, palette: .slateDark, pieceStyle: .soft)
        let image = try #require(picture.pngData(side: 400, scale: 1).flatMap(UIImage.init)?.cgImage)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: 400, height: 400, bitsPerComponent: 8, bytesPerRow: 400 * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 400, height: 400))
        let bytes = try #require(context.data)
        return Array(UnsafeRawBufferPointer(start: bytes, count: 400 * 400 * 4))
    }

    @Test(arguments: [false, true]) func theBoardDrawsEveryMarkWhereItBelongs(isFlipped: Bool) throws {
        var content = BoardContent(still: try Board(fen: "7k/8/8/4K3/8/8/8/8 w - - 0 1"), isFlipped: isFlipped)
        let plain = try pixels(of: content)
        content.lessonMarks = LessonMarks(
            area: LessonArea(corner: Square("a1"), opposite: Square("c3")), squares: [Square("g2")],
            arrows: [[Square("b7"), Square("f7")]], spoken: nil
        )
        let marked = try pixels(of: content)
        let ink = Palette.slateDark.board.lessonMark.resolve(in: EnvironmentValues())
        let inkBytes = [ink.red, ink.green, ink.blue].map { Int(($0 * 255).rounded()) }

        /// The squares that have such a pixel. `inset` leaves out the edges, where the outline of a neighbour shows.
        func squares(inset: Int, where isWanted: (_ pixel: Int) -> Bool) -> Set<String> {
            let geometry = BoardGeometry(side: 400, isFlipped: isFlipped)
            return Set(Square.all.filter { square in
                let left = geometry.column(of: square) * 50
                let top = geometry.row(of: square) * 50
                return (top + inset..<top + 50 - inset).contains { y in
                    (left + inset..<left + 50 - inset).contains { x in isWanted((y * 400 + x) * 4) }
                }
            }.map(\.name))
        }
        func changes(_ pixel: Int) -> Bool { marked[pixel..<pixel + 3] != plain[pixel..<pixel + 3] }
        func getsInk(_ pixel: Int) -> Bool {
            changes(pixel) && (0..<3).allSatisfy { abs(Int(marked[pixel + $0]) - inkBytes[$0]) <= 8 }
        }

        let area: Set = ["a1", "a2", "a3", "b1", "b2", "b3", "c1", "c2", "c3"]
        let others: Set = ["g2", "b7", "c7", "d7", "e7", "f7"]
        // The veil, the brackets and the arrow, and nothing on any other square.
        #expect(squares(inset: 3, where: changes) == area.union(others))
        #expect(squares(inset: 3, where: getsInk) == others)
        // The outline goes around the area and not through it.
        #expect(squares(inset: 0, where: getsInk).intersection(area) == area.subtracting(["b2"]))
    }
}
