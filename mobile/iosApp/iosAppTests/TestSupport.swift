@testable import Endgames
@preconcurrency import EndgameCore
import CoreText
import SwiftUI
import Testing
import UIKit

/// Answers with the moves a test has lined up, and otherwise lets the shared code wait.
nonisolated final class ScriptedEngine: PlatformEngine, @unchecked Sendable {
    struct Search {
        let fen: String
        let moves: [String]
        let completion: SearchCompletion
        let handle: Handle
    }

    final class Handle: SearchHandle, @unchecked Sendable {
        private(set) var isCancelled = false
        func cancel() { isCancelled = true }
    }

    private(set) var searches: [Search] = []
    var replies: [String] = []
    var fails = false

    /// Starts over for another game in the same test.
    func reset() {
        searches = []
        replies = []
    }

    func search(
        fen: String, moves: [String], depth: Int32, enough: Int32, milliseconds: Int32, completion: SearchCompletion
    ) -> any SearchHandle {
        let search = Search(fen: fen, moves: moves, completion: completion, handle: Handle())
        searches.append(search)
        if fails {
            DispatchQueue.global().async { completion.failed() }
        } else if !replies.isEmpty {
            let reply = replies.removeFirst()
            DispatchQueue.global().async { completion.found(move: reply) }
        }
        return search.handle
    }
}

final class RecordingFeedback: FeedbackPlaying {
    private(set) var cues: [FeedbackCue] = []
    /// The sets of the samples, and `nil` where one was stopped.
    private(set) var samples: [SoundSet?] = []
    private(set) var announcements: [String] = []

    func play(_ cue: FeedbackCue) { cues.append(cue) }
    func playSample(of set: SoundSet) { samples.append(set) }
    func stopSample() { samples.append(nil) }
    func announce(_ text: String) { announcements.append(text) }
}

extension AppServices {
    /// Services with their own storage and no network.
    ///
    /// - Parameters:
    ///   - solved: Positions that are solved already, by the id of their lesson.
    ///   - positions: Positions of the catalogue that are solved already.
    static func forTesting(
        engine: any PlatformEngine, feedback: any FeedbackPlaying = RecordingFeedback(), movesToMate: Bool = false,
        searchSeconds: Int32 = 10, searchDepth: Int32 = 20, solving solved: [String: [Int]] = [:],
        positions: [PositionId] = [], rehearsal: Rehearsal? = nil
    ) throws -> AppServices {
        func make(in directory: URL) throws -> AppServices {
            try AppServices(
                engine: engine, feedback: feedback, storageDirectory: directory, rehearsal: rehearsal,
                bundle: Bundle(for: AppServices.self)
            )
        }
        func newDirectory() -> URL {
            .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        }
        let directory = newDirectory()
        if !solved.isEmpty || !positions.isEmpty {
            let graph = try make(in: newDirectory()).graph
            try saveProgress(in: directory, solving: solved.flatMap { id, indices in
                indices.map { graph.lessonCatalog[id].positions[$0].endgame.fen }
            } + positions.map { graph.positionCatalog.position(at: $0).fen })
        }
        let services = try make(in: directory)
        services.graph.settingsRepository.setPractice(PracticeSettings(
            useTablebase: false, countsRepetition: true, searchDepth: searchDepth, searchSeconds: searchSeconds,
            trivialPositions: .ask, showsMovesToMate: movesToMate, allowsPremoves: true
        ))
        return services
    }

    /// Writes the file that the shared code keeps progress in.
    private static func saveProgress(in directory: URL, solving fens: [String]) throws {
        let results = Dictionary(uniqueKeysWithValues: fens.map { ($0, 21) })
        let progress = try JSONSerialization.data(
            withJSONObject: ["generation": 0, "results": results, "lineage": "0123456789ab"] as [String: Any]
        )
        /// A field of a protocol buffer, which is its number, the length of its content and the content.
        func field(_ number: UInt8, _ content: Data) -> Data {
            var data = Data([number << 3 | 2])
            var length = content.count
            while length > 127 {
                data.append(UInt8(length & 127 | 128))
                length >>= 7
            }
            data.append(UInt8(length))
            return data + content
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try field(1, field(1, Data("progress".utf8)) + field(2, field(5, progress)))
            .write(to: directory.appending(path: "progress.preferences_pb"))
    }
}

/// Waits for something that arrives through the shared code's own tasks. It ends as soon as that is there, so the limit
/// only matters when a test fails. It is generous, because GitHub's machines can be very slow.
func eventually(
    _ what: Comment, within limit: Duration = .seconds(60), sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () -> Bool
) async throws {
    let deadline = ContinuousClock.now + limit
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record(what, sourceLocation: sourceLocation)
            throw CancellationError()
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}

/// The height of the longest thing that scrolls in a view, which fills a window of this size.
func pageHeight(of view: some View, in viewport: CGSize) throws -> CGFloat {
    let window = UIWindow(frame: CGRect(origin: .zero, size: viewport))
    window.rootViewController = UIHostingController(rootView: view)
    window.isHidden = false
    defer { window.isHidden = true }
    window.layoutIfNeeded()
    func pages(in view: UIView) -> [UIScrollView] {
        [view as? UIScrollView].compactMap(\.self) + view.subviews.flatMap(pages)
    }
    // The row of moves scrolls too, but is lower.
    return try #require(pages(in: window).map(\.contentSize.height).max())
}

/// Tests that run outside the app do not have its fonts yet.
func appFont(_ weight: FigtreeWeight, size: CGFloat) throws -> UIFont {
    let bundle = Bundle(for: AppServices.self)
    for file in try #require(bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil)) {
        CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
    }
    return try #require(UIFont(name: weight.fontName, size: size))
}

extension Square {
    convenience init(_ name: String) {
        let characters = Array(name.utf8)
        self.init(file: Int32(characters[0]) - 97, rank: Int32(characters[1]) - 49)
    }
}
