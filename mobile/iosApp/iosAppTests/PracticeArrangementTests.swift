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

    @Test func theBoardReachesTheEdgesOfAPhoneWithABarAtTheTop() {
        let (upright, side) = (EdgeInsets(), EdgeInsets(top: 0, leading: 62, bottom: 0, trailing: 62))
        #expect(PracticeArrangement.phone.boardReachesEdges(safeArea: upright))
        #expect(!PracticeArrangement.wide.boardReachesEdges(safeArea: side))
        #expect(!PracticeArrangement.tall.boardReachesEdges(safeArea: upright))
        // A closed iPhone Duo.
        for (leading, trailing) in [(84.0, 0.0), (0, 84)] {
            let bar = EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
            #expect(!PracticeArrangement.phone.boardReachesEdges(safeArea: bar))
        }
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
        // Windows on an iPad. The board keeps at least 0.55 of the width.
        (CGSize(width: 925, height: 700), 573.0, 280.0),
        (CGSize(width: 900, height: 640), 548.0, 280.0),
        (CGSize(width: 704, height: 596), 387.2, 244.8),
        (CGSize(width: 640, height: 560), 352.0, 216.0),
        // As wide as an open iPhone Duo, but lower. There is still room around everything.
        (CGSize(width: 867, height: 520), 484.0, 311.0)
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
        // The controls are as wide as on a phone that needs no margin.
        let both = EdgeInsets(top: 0, leading: 62, bottom: 0, trailing: 62)
        #expect(sides.column == PracticeLayout.Sides(viewport: viewport, safeArea: both).column)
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

    /// A window on an iPad that is too low for that room keeps a small margin, which a narrow one takes from the board.
    @Test(arguments: [
        CGSize(width: 760, height: 420), CGSize(width: 700, height: 340), CGSize(width: 460, height: 440),
        CGSize(width: 420, height: 372)
    ])
    func aLowWindowHasMargins(viewport: CGSize) {
        let sides = PracticeLayout.Sides(viewport: viewport)
        #expect(!sides.isRoomy)
        #expect(sides.boardX == Spacing.medium)
        #expect(abs(viewport.width - sides.columnX - sides.column - Spacing.medium) < 0.01)
        #expect(sides.column > viewport.width * 0.38 - Spacing.large - 0.01)
    }

    /// A closed and upright iPhone Duo, with its bar on either side.
    @Test(arguments: [(84.0, 0.0), (0.0, 84.0)])
    func everythingIsAsWideAsABoardThatReachesNoEdge(leading: CGFloat, trailing: CGFloat) async throws {
        let bar = EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
        let frames = try await frames(in: CGSize(width: 382, height: 562), safeArea: bar)
        for frame in frames {
            #expect(frame.minX == 26)
            #expect(frame.width == 330)
        }
        #expect(frames[1].height == 330)
        #expect(frames[1].minY == frames[0].maxY + Spacing.small)
        #expect(frames[4].maxY <= 562)
    }

    /// The same phone with very large text. The board is as small as it gets, so nothing is gained by narrow lines.
    @Test func largeTextKeepsTheWholeWidth() async throws {
        let bar = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 84)
        let frames = try await frames(
            in: CGSize(width: 382, height: 562), safeArea: bar, heights: [124, 0, 58, 40, 68]
        )
        #expect(frames.map(\.minX) == [16, 61, 12, 16, 16])
        #expect(frames.map(\.width) == [350, 260, 358, 350, 350])
    }

    /// iPhone 18 Pro and SE. On the second one the board is a little narrower than the screen.
    @Test(arguments: [(CGSize(width: 402, height: 724), 402.0), (CGSize(width: 375, height: 593), 369.0)])
    func otherPhonesKeepTheirMargins(viewport: CGSize, board: CGFloat) async throws {
        let frames = try await frames(in: viewport)
        #expect(frames.map(\.minX) == [16, (viewport.width - board) / 2, 12, 16, 16])
        #expect(frames[1].width == board)
    }

    /// Of the goal, the board, the move strip, the status and the tools. They have their heights at the default size of
    /// text, unless there are others. The board takes its height from the layout.
    private func frames(
        in viewport: CGSize, safeArea: EdgeInsets = EdgeInsets(), heights: [CGFloat] = [50, 0, 54, 20, 60]
    ) async throws -> [CGRect] {
        let space = UIView()
        let views = (0..<5).map { _ in UIView() }
        let window = UIWindow(frame: CGRect(origin: .zero, size: viewport))
        window.rootViewController = UIHostingController(
            rootView: PracticeLayout(viewport: viewport, safeArea: safeArea) {
                ForEach(Array(zip(views, heights)), id: \.0) { Probe(view: $0, height: $1) }
            }
            .background { Probe(view: space, height: 0) }
        )
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        try await eventually("every part is in the window") { views.allSatisfy { $0.window != nil } }
        return views.map { $0.convert($0.bounds, to: space) }
    }

    /// Takes the space it is offered, and otherwise has a height of its own.
    private struct Probe: UIViewRepresentable {
        let view: UIView
        let height: CGFloat

        func makeUIView(context: Context) -> UIView { view }
        func updateUIView(_ view: UIView, context: Context) {}
        func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? {
            proposal.replacingUnspecifiedDimensions(by: CGSize(width: 0, height: height))
        }
    }
}
