@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

/// Premoves on the practice screen. The rules themselves are tested with the shared code.
struct PracticePremoveTests {
    private let engine = ScriptedEngine()
    private let feedback = RecordingFeedback()

    /// 1. f4 Rg8+ and the king can go to f3, but the pawn cannot go to f5.
    private static let rookEnding = "5r2/8/2k5/8/8/6K1/5P2/3R4 w - - 0 1"

    /// Plays a move that the opponent thinks about until the test answers.
    private func premoving(
        _ fen: String = rookEnding, after from: String = "f2", _ to: String = "f4",
        _ body: (PracticeViewModel) async throws -> Void
    ) async throws {
        let services = try AppServices.forTesting(engine: engine, feedback: feedback)
        let model = try PracticeViewModel(
            services: services, start: .custom(fen: fen, goal: .checkmate), resultDelay: .zero, copy: { _ in }
        )
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        play(from, to, in: model)
        try await eventually("the opponent thinks") { engine.searches.count == 1 }
        try await body(model)
    }

    private func play(_ from: String, _ to: String, in model: PracticeViewModel) {
        model.send(.board(.pickUp(Square(from))))
        model.send(.board(.tap(Square(to))))
    }

    /// The opponent plays `move`, and the test goes on as soon as it shows.
    private func reply(_ move: String, in model: PracticeViewModel) async throws {
        let count = model.state.strip.count
        engine.searches.last?.completion.found(move: move)
        try await eventually("the reply shows") { model.state.strip.count > count }
    }

    // MARK: Queueing

    @Test func movesWaitWhileTheOpponentThinks() async throws {
        try await premoving { model in
            #expect(model.state.board.isPremoving)
            #expect(!model.state.canRequestHint)
            play("g3", "f3", in: model)
            model.send(.board(.drop(from: Square("f3"), to: Square("g4"))))

            #expect(model.state.premoves.map(\.san) == ["Kf3", "Kg4"])
            #expect(model.state.premoves.map(\.spoken) == ["Premove 1, king to f3", "Premove 2, king to g4"])
            #expect(model.state.strip.map(\.san) == ["f4"])
            #expect(model.state.status.title == "Black is thinking")
            #expect(model.state.board.selected == nil)
            #expect(feedback.cues.filter { $0 == .premove }.count == 2)
            #expect(feedback.cues.filter { $0 == .move }.count <= 1, "only the move that was played")
            #expect(feedback.announcements.suffix(2) == ["Premove 1, king to f3", "Premove 2, king to g4"])
        }
    }

    @Test func aPremovePlaysAfterTheReply() async throws {
        try await premoving { model in
            play("g3", "f3", in: model)
            play("f3", "g4", in: model)
            try await reply("f8g8", in: model)
            #expect(model.state.strip.map(\.san) == ["f4", "Rg8+"])
            #expect(model.state.status.title == "Black is thinking")
            #expect(model.state.premoves.count == 2)

            try await eventually("the premove plays") { model.state.strip.count == 3 }
            #expect(model.state.strip.last?.san == "Kf3")
            #expect(model.state.premoves.map(\.spoken) == ["Premove 1, king to g4"])
            try await eventually("it is spoken") { feedback.announcements.contains("White: king to f3") }
        }
    }

    @Test func aRefusedPremoveSaysWhy() async throws {
        try await premoving { model in
            play("f4", "f5", in: model)
            try await reply("f8g8", in: model)
            try await eventually("the premove is refused") { model.state.premoves.isEmpty }
            try await eventually("the reason shows") { model.state.status.detail != nil }
            #expect(model.state.status == PracticeStatus(
                title: "You are in check. Your move", detail: "Premove cleared, f5 is not possible",
                spokenDetail: "Premove cleared, pawn to f5 is not possible"
            ))
            #expect(feedback.announcements.last == "Premove cleared, pawn to f5 is not possible")
        }
    }

    @Test func aRefusedPremoveDoesNotHideThatTheWinIsGone() async throws {
        try await premoving { model in
            play("f4", "f5", in: model)
            engine.searches.last?.completion.found(move: "f8g8", centipawns: 0)
            // The news about the reply comes first.
            try await eventually("the reason shows") {
                model.state.status.detail == "Premove cleared, f5 is not possible"
            }
            #expect(model.state.status.title == "The win has slipped away")
            #expect(feedback.announcements.last
                == "The win has slipped away. Premove cleared, pawn to f5 is not possible")
        }
    }

    @Test func aRefusedPremoveComesBeforeGoodNews() async throws {
        try await premoving { model in
            play("f4", "f5", in: model)
            engine.searches.last?.completion.found(move: "f8g8", mateIn: -9)
            // The news about the reply comes first.
            try await eventually("the reason shows") {
                model.state.status.detail == "Premove cleared, f5 is not possible"
            }
            #expect(model.state.status.title == "You are in check. Your move")
        }
    }

    @Test func aPremoveCanTakeAnOwnPiecesSquare() async throws {
        try await premoving { model in
            model.send(.board(.pickUp(Square("g3"))))
            #expect(model.state.board.destinations.contains(Square("f4")))
            model.send(.board(.tap(Square("f4"))))
            #expect(model.state.premoves.map(\.san) == ["Kxf4"])

            // Picking up the piece that stands there does not play to its square.
            model.send(.board(.pickUp(Square("d1"))))
            model.send(.board(.pickUp(Square("f4"))))
            #expect(model.state.board.selected == Square("f4"))
            #expect(model.state.premoves.count == 1)
        }
    }

    @Test func premovesTakeThePlaceOfWhatWasPlayedBefore() async throws {
        try await premoving { model in
            try await reply("f8g8", in: model)
            model.send(.step(.back))
            #expect(model.state.strip.count == 2)
            model.send(.requestReply)
            play("g3", "f3", in: model)
            #expect(model.state.strip.map(\.san) == ["f4"])
            #expect(model.state.premoves.count == 1)
            model.send(.clearPremoves)
            #expect(model.state.strip.count == 2)
        }
    }

    // MARK: A reply in the middle of something

    @Test func aDragGoesOnAsAnOrdinaryMove() async throws {
        try await premoving { model in
            model.send(.board(.pickUp(Square("g3"))))
            try await reply("f8g8", in: model)
            try await eventually("it is the player's turn") { !model.state.board.isPremoving }
            #expect(model.state.board.selected == Square("g3"))
            // The rook now keeps the king off the g-file.
            #expect(!model.state.board.destinations.contains(Square("g4")))
            model.send(.board(.drop(from: Square("g3"), to: Square("f3"))))
            #expect(model.state.strip.map(\.san) == ["f4", "Rg8+", "Kf3"])
            #expect(model.state.premoves.isEmpty)
        }
    }

    @Test func aDraggedPieceCanBeTaken() async throws {
        try await premoving("8/8/8/8/8/6K1/2k2P2/3R4 w - - 0 1") { model in
            model.send(.board(.pickUp(Square("d1"))))
            #expect(model.state.board.canPickUp(Square("d1")))
            try await reply("c2d1", in: model)
            #expect(model.state.board.selected == nil)
            #expect(!model.state.board.canPickUp(Square("d1")))
            model.send(.board(.drop(from: Square("d1"), to: Square("d8"))))
            #expect(model.state.strip.map(\.san) == ["f4", "Kxd1"])
        }
    }

    @Test func aDraggedPieceMovesAwayWithItsOldPremove() async throws {
        try await premoving { model in
            play("g3", "f3", in: model)
            try await reply("f8g8", in: model)
            // The player wants another square for the king, but the premove is faster.
            model.send(.board(.pickUp(Square("g3"))))
            try await eventually("the premove plays") { model.state.strip.count == 3 }
            #expect(model.state.board.selected == nil)
            model.send(.board(.drop(from: Square("g3"), to: Square("h3"))))
            #expect(model.state.premoves.isEmpty)
        }
    }

    @Test func aPromotionCanBeChosenBeforeAndAfterTheReply() async throws {
        let fen = "8/P7/2k5/8/8/6K1/8/8 w - - 0 1"
        for repliesFirst in [false, true] {
            engine.reset()
            try await premoving(fen, after: "g3", "g4") { model in
                play("a7", "a8", in: model)
                #expect(model.state.board.promotion?.side == .white)
                #expect(model.state.board.promotion?.choices == [.queen, .rook, .bishop, .knight])
                #expect(model.state.premoves.isEmpty)
                if repliesFirst {
                    try await reply("c6d6", in: model)
                    #expect(model.state.board.promotion != nil)
                    model.send(.board(.promote(.rook)))
                    #expect(model.state.premoves.isEmpty)
                } else {
                    model.send(.board(.promote(.rook)))
                    #expect(model.state.premoves.map(\.spoken) == ["Premove 1, pawn to a8, then rook"])
                    try await reply("c6d6", in: model)
                    try await eventually("the pawn promotes") { model.state.strip.count == 3 }
                }
                #expect(model.state.strip.map(\.san) == ["Kg4", "Kd6", "a8=R"])
            }
        }
    }

    @Test func aPromotionThatTheReplyPreventsIsCalledOff() async throws {
        try await premoving("8/P7/1k6/8/8/6K1/8/8 w - - 0 1", after: "g3", "g4") { model in
            play("a7", "a8", in: model)
            #expect(model.state.board.promotion != nil)
            try await reply("b6a7", in: model)
            #expect(model.state.board.promotion == nil)
            model.send(.board(.promote(.queen)))
            #expect(model.state.strip.count == 2)
        }
    }

    // MARK: Clearing

    @Test func aFingerOnClearDecides() async throws {
        for clears in [true, false] {
            engine.reset()
            try await premoving { model in
                play("g3", "f3", in: model)
                model.send(.holdPremoves(true))
                try await reply("f8g8", in: model)
                try await Task.sleep(for: .milliseconds(800))
                #expect(model.state.strip.count == 2)
                #expect(model.state.premoves.count == 1)

                if clears {
                    model.send(.clearPremoves)
                    #expect(model.state.premoves.isEmpty)
                    #expect(model.state.status.title == "You are in check. Your move")
                    #expect(feedback.announcements.last == "Premove cleared")
                    // A late tap on what is now the Hint button.
                    #expect(!model.state.canRequestHint)
                    model.send(.hint)
                    #expect(model.state.activity == .idle)
                    try await eventually("a hint can be asked for") { model.state.canRequestHint }
                } else {
                    model.send(.holdPremoves(false))
                    try await eventually("the premove plays") { model.state.strip.count == 3 }
                }
            }
        }
    }

    @Test func aPlayerWhoComesBackSeesTheReplyFirst() async throws {
        try await premoving { model in
            play("g3", "f3", in: model)
            model.send(.setAway(true))
            try await reply("f8g8", in: model)
            try await Task.sleep(for: .milliseconds(800))
            #expect(model.state.strip.count == 2)

            model.send(.setAway(false))
            try await Task.sleep(for: .milliseconds(200))
            #expect(model.state.strip.count == 2)
            try await eventually("the premove plays") { model.state.strip.count == 3 }
        }
    }

    @Test func aTapInTheStripRemovesWhatFollows() async throws {
        try await premoving { model in
            play("g3", "f3", in: model)
            play("f3", "g4", in: model)
            play("g4", "h5", in: model)
            model.send(.removePremove(model.state.premoves[1].id))
            #expect(model.state.premoves.map(\.san) == ["Kf3"])
            #expect(feedback.announcements.last == "2 premoves removed")
            model.send(.removePremove(model.state.premoves[0].id))
            #expect(model.state.premoves.isEmpty)
            #expect(model.state.activity == .replying)
        }
    }

    @Test func steppingBackAndSolvingInterruptTheOpponent() async throws {
        for (action, activity) in [(PracticeAction.step(.back), PracticeActivity.idle), (.solve, .solving)] {
            engine.reset()
            try await premoving { model in
                play("g3", "f3", in: model)
                model.send(action)
                #expect(model.state.premoves.isEmpty)
                #expect(model.state.activity == activity)
                try await eventually("the search stops") { engine.searches[0].handle.isCancelled }
            }
        }
    }

    @Test func anotherPositionStartsWithoutPremoves() async throws {
        let services = try AppServices.forTesting(engine: engine, feedback: feedback)
        let start = PracticeStart.position(PositionId(category: 0, subcategory: 0, index: 0))
        let model = try PracticeViewModel(services: services, start: start, resultDelay: .zero, copy: { _ in })
        play("c1", "g5", in: model)
        play("g5", "g7", in: model)
        #expect(model.state.premoves.count == 1)
        model.send(.nextPosition)
        #expect(model.state.premoves.isEmpty)
        #expect(!model.state.board.isPremoving)
    }
}
