@preconcurrency import EndgameCore
import Foundation

/// Launch arguments for screenshots and trial runs, such as `-position 0.0.3 -mode dark -theme plum`.
/// Release builds ignore them.
///
/// - `-position <category>.<subcategory>.<index>`: opens a position from the catalogue, counting from 0.
/// - `-category <category>`, `-screen lessons` and `-screen settings`: open another screen.
/// - `-lesson <id>`: opens a lesson, such as `-lesson lucena`. With `-lesson lucena.1`, its second position.
/// - `-approach <category>.<subcategory>`: opens how to approach a subcategory, counting from 0. With a position, as in
///   `-approach 6.0.5`, it opens on top of a game there.
/// - `-puzzle <moves>`: opens a random mate puzzle, or the one with `-fen <fen>`.
/// - `-fen <fen>` and `-goal win|draw`: opens any position.
/// - `-moves "e2e4 e7e5"`: plays these moves of both sides on the practice screen. Then the opponent plays as usual, but
///   without the tablebase.
/// - `-hint <move>`: asks for a hint after the moves, and this move is the answer.
/// - `-queue "g1f3 f1c4"`: queues these premoves after the moves. The opponent then thinks for ever.
///   These three keep nothing unless `-storage <folder>` is there. That folder then keeps the result, and that the
///   tablebase is off.
/// - `-report <file>`: writes "done" into the file once the screen shows and all of this has happened, or else what went
///   wrong.
/// - `-theme`, `-mode`, `-pieces`: change the look, such as `-theme green -mode light -pieces classic`.
/// - `-movesToMate on|off`, `-tablebase on|off`, `-premoves on|off`, `-easyWins ask|solve|playOn`: change settings.
/// - `-sound on|off`: plays sounds or not. Turn them off for trial runs, which play through the Mac's speakers.
/// - `-soundSet felt|wood|marimba|plain`: chooses the sounds.
/// - `-storage temporary`: starts with no progress and the default settings, and keeps nothing.
/// - `-storage <folder>`: keeps progress and settings in that folder, apart from the player's own.
struct LaunchOptions {
    private let values: [String: String]

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        #if DEBUG
        var values: [String: String] = [:]
        for (key, value) in zip(arguments, arguments.dropFirst()) where key.hasPrefix("-") {
            values[String(key.dropFirst())] = value
        }
        self.values = values
        #else
        values = [:]
        #endif
    }

    var storageDirectory: URL? {
        // Moves that the player did not make must not reach their progress, or turn off their tablebase.
        guard let storage = values["storage"] ?? (playsByItself ? "temporary" : nil) else { return nil }
        guard storage == "temporary" else { return URL(filePath: storage, directoryHint: .isDirectory) }
        return .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    }

    /// `nil` when nothing is to be played or reported.
    ///
    /// - Parameter patience: How long one step may take.
    func rehearsal(patience: Duration = .seconds(30)) -> Rehearsal? {
        guard playsByItself || values["report"] != nil else { return nil }
        return Rehearsal(
            moves: list("moves"), hint: values["hint"], premoves: list("queue"),
            report: values["report"].map { URL(filePath: $0, directoryHint: .notDirectory) }, patience: patience
        )
    }

    func path(in graph: any AppGraph) -> [Route] {
        switch values["screen"] {
        case "settings": return [.settings]
        case "lessons": return [.lessons]
        default: break
        }
        if let path = values["lesson"].flatMap({ lessonPath($0, in: graph.lessonCatalog) }) { return path }
        if let path = values["approach"].flatMap({ approachPath($0, in: graph.approachCatalog) }) { return path }
        let category = values["category"].flatMap(Int.init).map(Route.category)
        return [category, start(in: graph.positionCatalog).map(Route.practice)].compactMap(\.self)
    }

    private func lessonPath(_ value: String, in catalog: LessonCatalog) -> [Route]? {
        let parts = value.split(separator: ".").map(String.init)
        guard let id = parts.first, catalog.lesson(id: id) != nil else { return nil }
        let position = parts.dropFirst().first.flatMap(Int32.init).map { LessonPositionId(lesson: id, index: $0) }
        return [.lessons, .lesson(id)] + (position.map { [.practice(.lesson($0))] } ?? [])
    }

    private func approachPath(_ value: String, in catalog: ApproachCatalog) -> [Route]? {
        let place = value.split(separator: ".").compactMap { Int32($0) }
        guard (2...3).contains(place.count) else { return nil }
        let game = place.count == 3
            ? PositionId(category: place[0], subcategory: place[1], index: place[2]) : nil
        let subcategory = SubcategoryId(category: place[0], subcategory: place[1])
        guard let page = ApproachPresentation.route(to: subcategory, from: game, in: catalog) else { return nil }
        return [.category(Int(place[0]))] + (game.map { [.practice(.position($0))] } ?? []) + [page]
    }

    private func start(in catalog: PositionCatalog) -> PracticeStart? {
        let fen = values["fen"]
        if let moves = values["puzzle"].flatMap(Int32.init), let fen = fen ?? catalog.randomMatePuzzle(mateIn: moves) {
            return .matePuzzle(fen: fen, mateIn: Int(moves))
        }
        if let fen { return .custom(fen: fen, goal: values["goal"] == "draw" ? .draw : .checkmate) }
        let path = values["position"]?.split(separator: ".").compactMap { Int32($0) } ?? []
        guard path.count == 3 else { return nil }
        return .position(PositionId(category: path[0], subcategory: path[1], index: path[2]))
    }

    func apply(to services: AppServices) {
        if let playsSounds = isOn("sound") { services.feedbackSettings.playsSounds = playsSounds }
        if let soundSet = values["soundSet"].flatMap(SoundSet.init) { services.feedbackSettings.soundSet = soundSet }

        let repository = services.graph.settingsRepository
        let settings = repository.settings.value
        let old = settings.practice
        let practice = old.with(
            // It would reply in the place of the given moves.
            useTablebase: services.rehearsal?.needsPractice == true ? false : isOn("tablebase"),
            trivialPositions: choice("easyWins", from: ["ask": .ask, "solve": .solve, "playOn": .playOn]),
            showsMovesToMate: isOn("movesToMate"),
            allowsPremoves: isOn("premoves")
        )
        if practice != old { repository.setPractice(practice) }

        let look = settings.appearance
        let appearance = AppearanceSettings(
            theme: choice("theme", from: [
                "slate": .slate, "green": .green, "plum": .plum, "terracotta": .terracotta
            ]) ?? look.theme,
            mode: choice("mode", from: ["system": .system, "light": .light, "dark": .dark]) ?? look.mode,
            pieces: choice("pieces", from: ["soft": .soft, "classic": .classic]) ?? look.pieces
        )
        if appearance != look { repository.setAppearance(appearance) }
    }

    private var playsByItself: Bool { ["moves", "hint", "queue"].contains { values[$0] != nil } }

    private func list(_ key: String) -> [String] { values[key]?.split(separator: " ").map(String.init) ?? [] }

    private func isOn(_ key: String) -> Bool? { choice(key, from: ["on": true, "off": false]) }

    private func choice<Value>(_ key: String, from choices: [String: Value]) -> Value? {
        values[key].flatMap { choices[$0] }
    }
}
