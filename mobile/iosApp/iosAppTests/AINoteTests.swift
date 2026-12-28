@testable import Endgames
@preconcurrency import EndgameCore
import SwiftUI
import Testing

/// The note that a text was written with AI and may be wrong.
struct AINoteTests {
    private let services: AppServices

    init() throws { services = try .forTesting(engine: ScriptedEngine()) }

    @Test func itsWordsAreTheOnesThatWereAgreed() {
        #expect(LessonPresentation.aiNote
            == "Written with AI. The moves are checked by computer, but the explanations may be wrong.")
        #expect(LessonPresentation.reportMistake == "Report a mistake")
    }

    @Test func everyLessonHasIt() {
        let lessons = services.graph.lessonCatalog.lessons
        #expect(lessons.count == 26)
        for lesson in lessons {
            let state = LessonViewModel(services: services, lesson: lesson.id).state
            #expect(state.aiNote == LessonPresentation.aiNote, "\(lesson.name)")
        }
    }

    /// On an iPhone, and on an iPad on its side. Tests cannot read the screen, but a longer note makes the page longer.
    @Test(arguments: [
        (CGSize(width: 402, height: 724), LessonArrangement.page), (CGSize(width: 1158, height: 650), .columns)
    ])
    func itShowsInBothArrangements(viewport: CGSize, arrangement: LessonArrangement) throws {
        #expect(LessonArrangement(viewport) == arrangement)
        let state = LessonViewModel(services: services, lesson: "lucena").state
        var longer = state
        longer.aiNote = String(repeating: state.aiNote + "\n", count: 3)
        #expect(try pageHeight(longer, in: viewport) > pageHeight(state, in: viewport))
    }

    /// Touches count on the whole label and nowhere else. No test can touch it, so try that by hand after a change.
    @Test func theLabelOfItsLinkIsHighEnoughToTouch() throws {
        _ = try appFont(.semiBold, size: 15)
        let link = AINote(words: "").link
        for textSize in DynamicTypeSize.allCases {
            let label = height(link.label.dynamicTypeSize(textSize))
            #expect(label >= ControlSize.touch, "\(textSize)")
            #expect(height(link.dynamicTypeSize(textSize)) < label, "The page leaves room for the words only")
        }
    }

    private func height(_ view: some View) -> CGFloat {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: 1000)).height
    }

    /// The height of everything that scrolls below the board, or beside it.
    private func pageHeight(_ state: LessonScreenState, in viewport: CGSize) throws -> CGFloat {
        let window = UIWindow(frame: CGRect(origin: .zero, size: viewport))
        window.rootViewController = UIHostingController(rootView: LessonContentView(state: state) { _ in })
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        func pages(in view: UIView) -> [UIScrollView] {
            [view as? UIScrollView].compactMap(\.self) + view.subviews.flatMap(pages)
        }
        // The row of moves scrolls too, but is lower.
        return try #require(pages(in: window).map(\.contentSize.height).max())
    }
}
