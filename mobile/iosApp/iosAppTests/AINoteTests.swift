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
            == "The moves are checked by the engine. The explanations are written with AI and may be wrong.")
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
        func height(_ state: LessonScreenState) throws -> CGFloat {
            try pageHeight(of: LessonContentView(state: state) { _ in }, in: viewport)
        }
        #expect(try height(longer) > height(state))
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
}
