@testable import Endgames
@preconcurrency import EndgameCore
import Testing

struct PracticePresentationTests {
    private let win = Challenge(fen: "", goal: .checkmate, mateIn: 8, moveLimit: nil)
    private let draw = Challenge(fen: "", goal: .draw, mateIn: nil, moveLimit: nil)
    private let puzzle = Challenge(puzzle: "", mateIn: 3)

    /// White is always the player.
    private func result(
        _ end: GameEnd, _ challenge: Challenge, achieved: Bool, assisted: Bool = false, newBest: Bool = false,
        halfMoves: Int32 = 17, sideToMove: Side = .black, best: Attempt? = nil
    ) -> PracticeResult {
        PracticePresentation.result(
            PracticeOutcome(
                end: end, goalAchieved: achieved, isAssisted: assisted, isNewBest: newBest, halfMoves: halfMoves
            ),
            challenge: challenge, player: .white, sideToMove: sideToMove, best: best
        )
    }

    @Test func winsAreMeasuredAgainstTheFastest() {
        let best = result(.checkmate, win, achieved: true, newBest: true)
        #expect(best.message == "A new best for this position")
        #expect(best.comparison == .init(moves: 9, fastest: 8))

        let slower = result(.checkmate, win, achieved: true, best: Attempt.Solved(halfMoves: 15))
        #expect(slower.message == "Your best is 8 moves")
        let equal = result(.checkmate, win, achieved: true, best: Attempt.Solved(halfMoves: 17))
        #expect(equal.message == "Solved in 9 moves")
    }

    @Test func theSheetSaysInOneLineHowFastTheWinWas() {
        let faster = Attempt.Solved(halfMoves: 15), same = Attempt.Solved(halfMoves: 17)
        #expect(result(.checkmate, win, achieved: true, newBest: true, best: same).brief
            == "New best of 9 moves, the fastest is 8")
        #expect(result(.checkmate, win, achieved: true, best: same).brief == "Solved in 9 moves, the fastest is 8")
        #expect(result(.checkmate, win, achieved: true, best: faster).brief == "Solved in 9 moves, your best is 8")
        for isNewBest in [true, false] {
            #expect(result(.checkmate, win, achieved: true, newBest: isNewBest, halfMoves: 15, best: faster).brief
                == "Solved in 8 moves, as fast as possible")
        }
        // Without a fastest win to compare with.
        #expect(result(.checkmate, puzzle, achieved: true, halfMoves: 5).brief == "Solved in 3 moves")
        let unknown = Challenge(fen: "", goal: .checkmate, mateIn: nil, moveLimit: nil)
        #expect(result(.checkmate, unknown, achieved: true, newBest: true).brief == "New best of 9 moves")
    }

    @Test func theSheetGivesTheShortReason() {
        func text(_ result: PracticeResult) -> String { result.brief ?? result.message }
        #expect(text(result(.checkmate, win, achieved: true, assisted: true))
            == "You had help, so this one does not count")
        #expect(text(result(.fiftyMoves, draw, achieved: true, assisted: true))
            == "You had help, so this one does not count")
        #expect(text(result(.fiftyMoves, draw, achieved: true)) == "No capture or pawn move in fifty moves")
        #expect(text(result(.insufficientMaterial, draw, achieved: true)) == "Not enough pieces left to give mate")
        #expect(text(result(.threefoldRepetition, draw, achieved: true)) == "The same position came up three times")
        #expect(text(result(.threefoldRepetition, win, achieved: false)) == "You needed a win")
        #expect(text(result(.stalemate, win, achieved: false)) == "Black has no legal move. You needed a win")
        #expect(text(result(.checkmate, draw, achieved: false, sideToMove: .white))
            == "Step back to find a better defence")
        #expect(text(result(.checkmate, puzzle, achieved: false, halfMoves: 9))
            == "It took 5 moves, and the goal was 3")
    }

    @Test func theMainButtonLeadsOnAfterASuccess() {
        var solved = result(.checkmate, win, achieved: true)
        #expect(solved.wayOn(hasNext: true) == .nextPosition)
        #expect(solved.wayOn(hasNext: false) == .randomPosition)
        solved.lessonStep = .position(LessonPositionId(lesson: "lucena", index: 1))
        #expect(solved.wayOn(hasNext: true) == .lessonPosition(LessonPositionId(lesson: "lucena", index: 1)))
        solved.lessonStep = .samePosition
        #expect(solved.wayOn(hasNext: true) == .tryAgain)
        solved.lessonStep = .allFinished
        #expect(solved.wayOn(hasNext: true) == .allLessons)

        #expect(result(.stalemate, win, achieved: false).wayOn(hasNext: true) == .tryAgain)
    }

    @Test func helpIsMentionedAndNotMeasured() {
        let mate = result(.checkmate, win, achieved: true, assisted: true)
        #expect(mate.message == "You had help, so this one does not count")
        #expect(mate.comparison == nil)

        let held = result(.fiftyMoves, draw, achieved: true, assisted: true)
        #expect(held.title == "Draw")
        #expect(held.message
            == "Fifty moves went by without a capture or a pawn move. You had help, so this one does not count")
    }

    @Test func missedGoalsSayWhatHappened() {
        let mated = result(.checkmate, win, achieved: false, sideToMove: .white)
        #expect(mated.title == "You were checkmated")
        #expect(!mated.isSuccess)

        let late = result(.checkmate, puzzle, achieved: false, halfMoves: 9)
        #expect(late.title == "Checkmate, but late")
        #expect(late.message == "It took 5 moves, and the goal was 3")

        let stalemate = result(.stalemate, win, achieved: false)
        #expect(stalemate.title == "Stalemate")
        #expect(stalemate.message == "Black has no legal move. You needed a win")
    }

    @Test(arguments: GameEnd.allCases) func everyEndingHasWords(end: GameEnd) {
        for achieved in [true, false] {
            for challenge in [win, draw, puzzle] {
                let result = result(end, challenge, achieved: achieved)
                #expect(!result.title.isEmpty)
                #expect(!result.message.isEmpty)
                #expect(result.isSuccess == achieved)
            }
        }
    }

    /// White has just replied, and Black is the player.
    private func state(isEasyWin: Bool = false, end: GameEnd? = nil) throws -> PracticeUiState {
        PracticeUiState(
            board: try Board(fen: "8/3k4/1K6/P7/8/8/8/8 b - - 0 1"), legalMoves: [], activity: .idle, hint: nil,
            outcome: nil, end: end, line: [], currentIndex: -1, isAssisted: false, isManual: false,
            isAskingToSolveTrivialPosition: isEasyWin, canMove: false, canRequestReply: false,
            canStepBack: true, canStepForward: false, premoves: [], possiblePremoves: [], canRequestHint: false
        )
    }

    private func status(_ state: PracticeUiState) -> PracticeStatus {
        PracticePresentation.status(
            state, goal: .draw, player: .black, notices: [], isOffline: false, showsMovesToMate: false
        )
    }

    @Test func theStatusAsksAboutAnEasyWinAndNamesTheEnd() throws {
        let easyWin = status(try state(isEasyWin: true))
        #expect(easyWin.title == "Finish this win for you?")
        #expect(easyWin.announcement == "Finish this win for you?")

        #expect(status(try state(end: .threefoldRepetition))
            == PracticeStatus(title: "Draw by repetition", detail: "Step back to try something else"))
        #expect(status(try state(end: .fiftyMoves)).title == "Draw by fifty moves")
    }

    @Test func theStartSaysWhatCanBeTakenEnPassant() throws {
        func start(_ fen: String, currentIndex: Int32 = -1, hint: Move? = nil, isManual: Bool = false) throws
            -> PracticeStatus {
            status(PracticeUiState(
                board: try Board(fen: fen), legalMoves: [], activity: .idle, hint: hint, outcome: nil, end: nil,
                line: [], currentIndex: currentIndex, isAssisted: false, isManual: isManual,
                isAskingToSolveTrivialPosition: false, canMove: true, canRequestReply: false, canStepBack: false,
                canStepForward: false, premoves: [], possiblePremoves: [], canRequestHint: true
            ))
        }
        let white = "4k3/8/8/2pP4/8/8/8/4K3 w - c6 0 1"
        #expect(try start(white) == PracticeStatus(
            title: "Black has just played c7-c5", spokenTitle: "Black has just played c7 to c5"
        ))
        #expect(try start("4k3/8/8/8/2pP4/8/8/4K3 b - d3 0 1").title == "White has just played d2-d4")
        #expect(try start("8/8/8/2pP4/3K4/8/8/4k3 w - c6 0 1").title
            == "You are in check. Black has just played c7-c5")

        #expect(try start(white, currentIndex: 0).title == "Your move")
        #expect(try start(white.replacingOccurrences(of: "c6", with: "-")).title == "Your move")
        #expect(try start(white, hint: Move(from: Square("d5"), to: Square("c6"), promotion: nil)).title == "Try dxc6")
        #expect(try start(white, isManual: true).title == "White to move")
    }

    @Test func noticesKeepTheNumberToThemselves() {
        func words(_ notice: PracticeNotice, shows: Bool, goal: Goal = .checkmate) -> String? {
            PracticePresentation.words(for: notice, goal: goal, opponent: .black, showsMovesToMate: shows)
        }
        let mate = PracticeNotice.MateAvailable(moves: 4)
        #expect(words(mate, shows: false) == "You are still winning")
        #expect(words(mate, shows: true) == "You can give mate in 4 moves")
        #expect(words(mate, shows: false, goal: .draw) == "You can even win this now")
        #expect(words(PracticeNotice.FacingMate(moves: 1), shows: true) == "Black can give mate in 1 move")
        #expect(words(PracticeNotice.FacingMate(moves: 1), shows: false)?.contains("1") == false)
    }

    @Test func progressReadsNaturally() {
        func progress(
            _ attempt: Attempt?, _ challenge: Challenge, recorded: Bool = true, shows: Bool = false, name: String? = nil
        ) -> String {
            PracticePresentation.progress(
                attempt, challenge: challenge, isRecorded: recorded, showsMovesToMate: shows, name: name
            ).text
        }
        #expect(progress(nil, win) == "Not solved yet")
        #expect(progress(Attempt.Failed.shared, win) == "Missed last time")
        #expect(progress(Attempt.Solved(halfMoves: 17), win, shows: true) == "Mate in 8, solved in 9 moves")
        #expect(progress(Attempt.Solved(halfMoves: 60), draw, shows: true) == "Solved")
        #expect(progress(nil, win, recorded: false) == "Not part of your progress")
        #expect(progress(nil, puzzle) == "Give mate within 3 moves")

        #expect(progress(nil, win, name: "A bishop's pawn") == "A bishop's pawn, not solved yet")
        #expect(progress(Attempt.Solved(halfMoves: 17), win, shows: true, name: "Arrive second")
            == "Arrive second, mate in 8, solved in 9 moves")
        #expect(progress(Attempt.Failed.shared, draw, name: "Out of reach?") == "Out of reach? Missed last time")
    }

    private func credit(
        _ name: String, _ year: Int32?, _ attempt: Attempt? = nil, _ challenge: Challenge? = nil, shows: Bool = false
    ) -> PracticeProgress {
        PracticePresentation.progress(
            attempt, challenge: challenge ?? win, isRecorded: true, showsMovesToMate: shows,
            composer: Composer(name: name, year: year.map { KotlinInt(int: $0) })
        )
    }

    @Test func theComposerComesBeforeTheProgress() {
        let one = credit("E. Pogosyants", 1972)
        #expect(one == PracticeProgress(
            composer: ["E. Pogosyants, 1972", "E. Pogosyants", "Pogosyants"], result: "Not solved yet",
            spoken: "Composed by E. Pogosyants in 1972. Not solved yet"
        ))
        #expect(one.text == "E. Pogosyants, 1972. Not solved yet")
        #expect(one.lines.last == "Pogosyants. Not solved yet")

        let noYear = credit("G. Lolli", nil, Attempt.Solved(halfMoves: 23))
        #expect(noYear.lines == ["G. Lolli. Solved in 12 moves", "Lolli. Solved in 12 moves"])
        #expect(noYear.spoken == "Composed by G. Lolli. Solved in 12 moves")

        let two = credit("V. Smyslov and G. Levenfish", 1957, Attempt.Failed.shared)
        #expect(two.lines == [
            "V. Smyslov and G. Levenfish, 1957. Missed last time", "V. Smyslov and G. Levenfish. Missed last time",
            "Smyslov and Levenfish. Missed last time"
        ])
        #expect(two.spoken == "Composed by V. Smyslov and G. Levenfish in 1957. Missed last time")

        #expect(credit("N. Grigoriev", 1932, Attempt.Solved(halfMoves: 60), draw).text == "N. Grigoriev, 1932. Solved")
        #expect(credit("V. and M. Platov", 1909).composer == ["V. and M. Platov, 1909", "V. and M. Platov"])
        #expect(credit("W. Batley and others", 1914).composer.last == "Batley and others")
        #expect(credit("H. van der Heijden", 2001).composer.last == "van der Heijden")
        #expect(credit("Pfeiffer", nil).composer == ["Pfeiffer"])
    }

    @Test func theComposerComesBeforeTheMovesToMate() {
        #expect(credit("L. Prokeš", 1946, shows: true).text == "L. Prokeš, 1946. Mate in 8, not solved yet")
        let solved = credit("L. Prokeš", 1946, Attempt.Solved(halfMoves: 17), shows: true)
        #expect(solved.text == "L. Prokeš, 1946. Mate in 8, solved in 9")
        #expect(solved.spoken == "Composed by L. Prokeš in 1946. Mate in 8, solved in 9 moves")
    }

    /// Beside the king on an iPhone SE, even the shortest form of a name can be too wide, and then loses its last
    /// letters. That may happen only to long names, and to few of the 1,100 names with their years.
    @Test func onlyAFewLongNamesAreCutOnASmallPhone() throws {
        let catalog = try AppServices.forTesting(engine: ScriptedEngine()).graph.positionCatalog
        let composers = Set(catalog.categories.flatMap(\.subcategories).flatMap(\.games).compactMap(\.composer))
        #expect(composers.count > 1000)
        let font = TextStyle.detail.uiFont(growingLike: .subheadline, isBold: false, upTo: 15)
        #expect(font.fontName == "Figtree-Medium")
        let margins = 2 * Spacing.large, king = 50 + Spacing.medium
        func isTooWide(_ line: String) -> Bool {
            line.size(withAttributes: [.font: font]).width > 375 - margins - king
        }

        for (attempt, showsMovesToMate, most) in [
            (nil, false, 15), (Attempt.Failed.shared, false, 20), (Attempt.Solved(halfMoves: 23), false, 45),
            (nil, true, 75), (Attempt.Solved(halfMoves: 23), true, 65)
        ] {
            let cut = composers.filter { composer in
                credit(composer.name, composer.year?.int32Value, attempt, shows: showsMovesToMate)
                    .lines.allSatisfy(isTooWide)
            }
            #expect(cut.count <= most)
            #expect(cut.allSatisfy { $0.name.count > 16 })
        }
    }
}
