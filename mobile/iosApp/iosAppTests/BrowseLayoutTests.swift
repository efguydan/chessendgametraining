@testable import Endgames
@preconcurrency import EndgameCore
import CoreGraphics
import Testing

struct BrowseLayoutTests {
    @Test(arguments: [
        (CGSize(width: 375, height: 647), false, HomeArrangement.phone),
        // An iPhone on its side.
        (CGSize(width: 750, height: 381), false, .low),
        (CGSize(width: 820, height: 1136), false, .tall),
        (CGSize(width: 1180, height: 776), false, .wide),
        // Half of an iPad.
        (CGSize(width: 580, height: 776), false, .phone),
        // An iPad mini on its side, which has the least height.
        (CGSize(width: 1158, height: 650), false, .wide),
        // Windows on an iPad.
        (CGSize(width: 850, height: 604), false, .tall),
        (CGSize(width: 899, height: 700), false, .tall),
        (CGSize(width: 900, height: 700), false, .wide),
        (CGSize(width: 900, height: 599), false, .wideAndLow),
        // An iPhone Duo on its side, closed and open.
        (CGSize(width: 594, height: 350), false, .phone),
        (CGSize(width: 867, height: 575), false, .wideAndLow),
        (CGSize(width: 867, height: 553), false, .wideAndLow),
        // Very large text needs the width.
        (CGSize(width: 1180, height: 776), true, .tall),
        (CGSize(width: 867, height: 575), true, .tall)
    ])
    func homeFollowsTheSpace(size: CGSize, hasLargeText: Bool, expected: HomeArrangement) {
        #expect(HomeArrangement(size, hasLargeText: hasLargeText) == expected)
    }

    @Test func launchArgumentsOpenScreens() throws {
        let graph = try AppServices.forTesting(engine: ScriptedEngine()).graph
        func path(_ arguments: String...) -> [Route] { LaunchOptions(arguments: arguments).path(in: graph) }
        let position = PracticeStart.position(PositionId(category: 5, subcategory: 6, index: 10))
        #expect(path() == [])
        #expect(path("-category", "5") == [.category(5)])
        #expect(path("-category", "5", "-position", "5.6.10") == [.category(5), .practice(position)])
        #expect(path("-screen", "settings") == [.settings])
        #expect(path("-screen", "lessons") == [.lessons])
        #expect(path("-lesson", "lucena") == [.lessons, .lesson("lucena")])
        let lessonPosition = PracticeStart.lesson(LessonPositionId(lesson: "lucena", index: 1))
        #expect(path("-lesson", "lucena.1") == [.lessons, .lesson("lucena"), .practice(lessonPosition)])
        #expect(path("-lesson", "unknown") == [])
        let bishop = SubcategoryId(category: 6, subcategory: 0)
        let game = PositionId(category: 6, subcategory: 0, index: 5)
        #expect(path("-approach", "6.0") == [.category(6), .approach(bishop)])
        #expect(path("-approach", "6.0.5")
            == [.category(6), .practice(.position(game)), .approach(bishop, from: game)])
        #expect(path("-approach", "5.0") == [.category(5), .lesson("rook-against-pawn")])
        #expect(path("-approach", "2.3") == [])
        let fen = "6k1/R5P1/7K/1p1p4/1P1P4/P1P5/8/8 w - - 3 46"
        #expect(path("-puzzle", "3", "-fen", fen) == [.practice(.matePuzzle(fen: fen, mateIn: 3))])
        #expect(path("-fen", fen, "-goal", "draw") == [.practice(.custom(fen: fen, goal: .draw))])
    }
}
