@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct LessonPresentationTests {
    private let lessons: LessonCatalog
    private let progress: PlayerProgress

    init() throws {
        let graph = try AppServices.forTesting(engine: ScriptedEngine(), solving: ["lucena": [0]]).graph
        lessons = graph.lessonCatalog
        progress = graph.progressRepository.progress.value
    }

    @Test func aMoveIsReadOutBeforeItsNote() {
        let notes = LessonPresentation.notes(on: lessons["lucena"].line, introduction: lessons["lucena"].idea)
        #expect(notes.count == lessons["lucena"].line.count + 1)
        #expect(notes[0].text == "Shelter your king from the checks by building a bridge with your rook.")
        #expect(notes[0].spoken == notes[0].text)
        #expect(notes[1].text == "The bridge. The rook waits on the fourth rank.")
        #expect(notes[1].spoken == "White: rook to d4. The bridge. The rook waits on the fourth rank.")
        #expect(notes[4].text == "Black: rook to c1, check")
        #expect(notes[4].spoken == notes[4].text)
        #expect(notes.map(\.isAboutTheMove).prefix(5) == [false, false, true, false, true])
    }

    @Test func theBoardSaysWhatIsDrawnOnIt() {
        let lesson = lessons["square-of-the-pawn"]
        var board = BoardContent(still: lesson.start)
        let position = "Chess board. White: king f6. Black: king h1, pawn a5."
        #expect(LessonPresentation.spoken(board) == position)
        board.lessonMarks = lesson.startMarks
        #expect(LessonPresentation.spoken(board)
            == position + " The square of the pawn: a5 to e1. The king can step in, from f6 to e5.")
        // The note on this step says it already.
        board = BoardContent(still: lessons["philidor"].line[0].played.board)
        board.lessonMarks = lessons["philidor"].line[0].marks
        #expect(board.lessonMarks?.area != nil)
        #expect(LessonPresentation.spoken(board).hasSuffix("Black: king e8, rook b6."))
    }

    @Test func onlyTheTypicalMistakeStandsOut() {
        for lesson in lessons.lessons {
            let mistake = LessonPresentation.mistake(lesson.mistake)
            #expect(["The typical mistake", "The typical mistakes"].contains(mistake.start), "\(lesson.name)")
            #expect(mistake.rest.hasPrefix(" "), "\(lesson.name)")
            #expect(mistake.start + mistake.rest == lesson.mistake)
        }
    }

    @Test func otherNamesAreListed() {
        #expect(LessonPresentation.otherNames(of: lessons["philidor"])
            == "Also called: Third-rank defence, Sixth-rank defence")
        #expect(LessonPresentation.otherNames(of: lessons["opposition"]) == nil)
    }

    @Test func positionsSayWhoPlaysForWhat() {
        let positions = LessonPresentation.positions(of: lessons["lucena"], progress: progress)
        #expect(positions.map(\.goal).prefix(4).allSatisfy { $0 == "White to win" })
        #expect(positions[4].goal == "Black to draw")
        #expect(LessonPresentation.spoken(positions[0]) == "Position 1, Build the bridge, White to win, solved")
        #expect(LessonPresentation.spoken(positions[4])
            == "Position 5, Close enough to hold, Black to draw, not solved yet")
    }

    @Test func labelsMakeSenseOnTheirOwn() {
        #expect(LessonPresentation.spoken(LessonsSummary(finished: 4, total: 26))
            == "Lessons, classic endgames, 4 of 26 finished")
        var lesson = LessonPresentation.groups(of: lessons, progress: progress)[1].lessons[0]
        let start = "The Lucena position. Shelter your king from the checks by building a bridge with your rook."
        #expect(LessonPresentation.spoken(lesson) == start + " 1 of 5 solved")
        lesson.solved = 5
        #expect(LessonPresentation.spoken(lesson) == start + " Finished")
    }

    @Test func aFinishedLessonHidesNoHelp() {
        func result(isAssisted: Bool, next: Lesson?) -> PracticeResult {
            let outcome = PracticeOutcome(
                end: .checkmate, goalAchieved: true, isAssisted: isAssisted, isNewBest: false, halfMoves: 21
            )
            let position = lessons["lucena"].positions[3].endgame
            return LessonPresentation.result(
                PracticePresentation.result(
                    outcome, challenge: Challenge(position: position), player: .white, sideToMove: .black, best: nil
                ),
                of: outcome, in: lessons["lucena"], next: NextInLesson.LessonFinished(nextLesson: next),
                lessons: lessons
            )
        }
        let philidor = lessons["philidor"]
        let clean = result(isAssisted: false, next: philidor)
        #expect(clean.title == "Lesson finished")
        #expect(clean.message == "Checkmate in 11 moves. 5 of 5 solved")
        #expect(result(isAssisted: false, next: nil).title == "All lessons finished")

        // It still leads on.
        let helped = result(isAssisted: true, next: philidor)
        #expect(helped.title == "Checkmate")
        #expect(helped.message == "You had help, so this one does not count")
        #expect(helped.brief == nil)
        #expect(helped.lessonStep == clean.lessonStep)
        #expect(result(isAssisted: true, next: nil).message == helped.message)
        #expect(result(isAssisted: true, next: nil).lessonStep == .allFinished)
    }

    @Test func boardsAreSeenFromThePlayersSide() {
        let rook = LessonPresentation.groups(of: lessons, progress: progress)[1].lessons
        #expect(!rook[0].board.isFlipped)
        // Black defends in the Philidor position.
        #expect(rook[1].board.isFlipped)
    }

    @Test func smallBoardsHaveNoMarks() {
        let groups = LessonPresentation.groups(of: lessons, progress: progress)
        #expect(groups.flatMap(\.lessons).allSatisfy { $0.board.lessonMarks == nil })
    }
}
