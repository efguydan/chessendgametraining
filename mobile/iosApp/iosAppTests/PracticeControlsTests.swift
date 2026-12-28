@testable import Endgames
@preconcurrency import EndgameCore
import CoreText
import SwiftUI
import Testing

/// Views whose size decides whether the player can read them.
struct PracticeControlsTests {
    /// A row of tools on an iPhone Duo on its side, closed and open, and on an iPhone SE, on its side and upright.
    @Test(arguments: [(232, 64, 88), (280, 70, 124), (324, 92, 124), (343, 92, 143)] as [(CGFloat, CGFloat, CGFloat)])
    func theMainButtonHasRoom(row: CGFloat, tool: CGFloat, main: CGFloat) throws {
        #expect(ToolRow.toolWidth(in: row) == tool)
        #expect(row - 2 * (tool + Spacing.small) == main)
        let small = try appFont(.semiBold, size: 13)
        for title in ["Restart", "Solve", "Stop"] {
            #expect((title as NSString).size(withAttributes: [.font: small]).width <= tool - 2 * Spacing.small)
        }
    }

    /// Windows on an iPad can be narrower than any phone.
    @Test func theMainButtonIsNeverTheSmallest() {
        for row in stride(from: 100.0, through: 420, by: 1) {
            let tool = ToolRow.toolWidth(in: row)
            #expect(row - 2 * (tool + Spacing.small) >= tool - 0.01, "\(row) points")
        }
        #expect(abs(ToolRow.toolWidth(in: 159) - 143 / 3) < 0.01)
    }

    /// In the rows above, at every size of text that the button takes. Where a title does not fit on one line, each
    /// word has to fit on one of two.
    @Test(arguments: [88, 124, 130, 143] as [CGFloat])
    func everyWordOfTheMainButtonFits(width: CGFloat) throws {
        let font = try appFont(.extraBold, size: 19)
        let ways: [WayOn] = [.nextPosition, .randomPosition, .tryAgain, .nextLesson(""), .allLessons]
        let titles = [PracticePresentation.hintTitle, PracticePresentation.moveHintTitle, "Finish it"]
            + ways.map(PracticePresentation.title)
        for size in DynamicTypeSize.allCases where size <= .accessibility1 {
            let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
            let grown = UIFontMetrics(forTextStyle: .title3).scaledFont(for: font, compatibleWith: traits)
            for word in titles.flatMap({ $0.split(separator: " ") }) {
                let needed = (String(word) as NSString).size(withAttributes: [.font: grown]).width
                let smallest = needed * HoldButton.smallestScale
                #expect(smallest <= width - 2 * Spacing.small, "\(word) in \(width) points at \(size)")
            }
        }
    }

    /// Two lines are higher than the button itself at these sizes of text.
    @Test(arguments: [
        // A closed iPhone Duo on its side. There is so little room that several words always take two.
        ("Hint", 88, .accessibility1, false), ("Try again", 88, .xxLarge, true),
        // An open one, and a closed one that is upright.
        ("Try again", 124, .accessibility1, false), ("Next position", 124, .accessibility1, true),
        ("Next position", 130, .accessibility1, true),
        // An iPhone 18 Pro.
        ("Next position", 170, .accessibility1, false), ("Random position", 170, .accessibility1, true)
    ] as [(String, CGFloat, DynamicTypeSize, Bool)])
    func aTitleTakesTwoLinesBeforeItIsCutOff(
        title: String, width: CGFloat, textSize: DynamicTypeSize, takesTwo: Bool
    ) throws {
        _ = try appFont(.extraBold, size: 19)
        let button = MainActionButton(title: title) {}.dynamicTypeSize(textSize)
        let size = UIHostingController(rootView: button).sizeThatFits(in: CGSize(width: width, height: 1000))
        #expect((size.height > ControlSize.tool) == takesTwo)
    }

    /// The icon takes its own width, and only the title shrinks.
    @Test func theLeastWidthOfALineShrinksOnlyTheTitle() {
        #expect(abs(OneLine.leastWidth(line: 123, title: 100, smallestScale: 0.7) - 93) < 0.01)
        #expect(OneLine.leastWidth(line: 123, title: 100, smallestScale: 1) == 123)
    }

    /// The board on a phone takes what the tools leave, so it would jump if two lines made them higher.
    @Test(arguments: [232, 330, 343] as [CGFloat]) func theRowKeepsItsHeight(width: CGFloat) throws {
        _ = try appFont(.extraBold, size: 19)
        func height(_ title: String) -> CGFloat {
            let row = ToolRow {
                ToolButton(title: "Restart", systemImage: "arrow.counterclockwise") {}
                ToolButton(title: "Solve", systemImage: "play") {}
                MainActionButton(title: title) {}
            }
            return UIHostingController(rootView: row.dynamicTypeSize(.accessibility1))
                .sizeThatFits(in: CGSize(width: width, height: 1000)).height
        }
        #expect(height("Hint") == height("Random position"))
    }

    /// From half an iPad's narrowest window to a phone on its side.
    @Test(arguments: [88, 143, 161, 170, 320] as [CGFloat])
    func theButtonThatClearsPremovesIsNeverCutOff(width: CGFloat) throws {
        let font = try appFont(.bold, size: 16)
        // Its margins, the cross and the space after it.
        let room = width - 2 * Spacing.small - (HoldButton.showsIcon(width: width) ? 13 + 7 : 0)
        let lines = HoldButton.lines(width: width, .large)
        for text in ["Clear premove", "Clear 3 premoves", "Clear 12 premoves"] {
            // A line breaks between words, so the longest one has to fit.
            let parts = lines == 1 ? [text] : ["Clear 12", "premoves"]
            for part in parts {
                let needed = (part as NSString).size(withAttributes: [.font: font]).width
                #expect(needed * HoldButton.smallestScale <= room, "\(part) in \(width) points")
            }
        }
    }

    /// A second line in the sheet would cover the board.
    private func expectOneLine(_ text: String, in font: UIFont, scale: CGFloat = 1, width: CGFloat = 375) {
        let needed = (text as NSString).size(withAttributes: [.font: font]).width * scale
        // Without the margins.
        #expect(needed <= width - 2 * 18, "\(text)")
    }

    @Test func theResultOfALessonNeedsOneLine() throws {
        let body = try appFont(.medium, size: 17)
        let lessons = try AppServices.forTesting(engine: ScriptedEngine()).graph.lessonCatalog
        for lesson in lessons.lessons {
            let outcome = PracticeOutcome(
                end: .checkmate, goalAchieved: true, isAssisted: false, isNewBest: false, halfMoves: 21
            )
            let result = LessonPresentation.result(
                PracticeResult(title: "", message: "", isSuccess: true), of: outcome, in: lesson,
                next: NextInLesson.LessonFinished(nextLesson: lesson), lessons: lessons
            )
            expectOneLine(try #require(result.brief), in: body)
        }
    }

    @Test(arguments: GameEnd.allCases) func theResultInTheSheetNeedsOneLine(end: GameEnd) throws {
        let (title, body) = (try appFont(.extraBold, size: 34), try appFont(.medium, size: 17))
        for challenge in [
            Challenge(fen: "", goal: .checkmate, mateIn: 119, moveLimit: nil),
            Challenge(fen: "", goal: .draw, mateIn: nil, moveLimit: nil),
            Challenge(puzzle: "", mateIn: 10)
        ] {
            for (achieved, assisted) in [(true, false), (true, true), (false, false)] {
                for sideToMove in [Side.white, .black] {
                    // A mate only misses the goal when it comes too late.
                    if !achieved, sideToMove == .black, challenge.moveLimit == nil, end == .checkmate { continue }
                    let result = PracticePresentation.result(
                        PracticeOutcome(
                            end: end, goalAchieved: achieved, isAssisted: assisted, isNewBest: true, halfMoves: 245
                        ),
                        challenge: challenge, player: .white, sideToMove: sideToMove, best: nil
                    )
                    // Also with Display Zoom, which makes the smallest phones 320 points wide.
                    expectOneLine(result.title, in: title, scale: ResultContent.smallestTitle, width: 320)
                    expectOneLine(result.brief ?? result.message, in: body)
                }
            }
        }
    }

    /// Tests that run outside the app do not have its fonts yet.
    private func appFont(_ weight: FigtreeWeight, size: CGFloat) throws -> UIFont {
        let bundle = Bundle(for: AppServices.self)
        for file in try #require(bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil)) {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
        return try #require(UIFont(name: weight.fontName, size: size))
    }

    /// The strip has to follow its own growth, for moves and for premoves.
    @Test(arguments: [(1, 8), (8, 1), (5, 4)]) func whatIsNewAtTheEndIsInView(moves: Int, premoves: Int) async throws {
        let strip = StripModel()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 80))
        window.isHidden = false
        defer { window.isHidden = true }

        func hiddenWidth() async throws -> CGFloat {
            try await Task.sleep(for: .milliseconds(400))
            window.layoutIfNeeded()
            let scroll = try #require(window.firstScrollView)
            return scroll.contentSize.width - scroll.bounds.maxX
        }

        window.rootViewController = UIHostingController(rootView: StripHost(model: strip))
        for count in 1...moves + premoves {
            if count <= moves { strip.addMove(Int32(count)) } else { strip.addPremove(Int32(count)) }
            #expect(try await abs(hiddenWidth()) < 1, "\(count) of \(moves) moves and \(premoves) premoves")
        }
        // The same strip on a screen that opens with it.
        window.rootViewController = UIHostingController(rootView: StripHost(model: strip))
        #expect(try await abs(hiddenWidth()) < 1)
    }
}

@Observable private final class StripModel {
    private(set) var moves: [MoveStripItem] = []
    private(set) var premoves: [PremoveItem] = []

    func addMove(_ id: Int32) {
        moves.append(.init(id: id, number: "\(id).", san: "Rd\(id)", spoken: "", isPlayed: true, alternatives: []))
    }

    func addPremove(_ id: Int32) {
        premoves.append(.init(id: .init(value: id), san: "Rd\(id)", spoken: ""))
    }
}

private struct StripHost: View {
    let model: StripModel

    var body: some View {
        MoveStrip(
            moves: model.moves, currentMove: model.moves.last?.id, premoves: model.premoves, canStepBack: true,
            canStepForward: false, onStep: { _ in }
        )
    }
}

private extension UIView {
    var firstScrollView: UIScrollView? {
        self as? UIScrollView ?? subviews.lazy.compactMap(\.firstScrollView).first
    }
}
