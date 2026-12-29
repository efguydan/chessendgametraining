@testable import Endgames
import AVFoundation
import SwiftUI
import Testing

struct SoundPlayerTests {
    private let room = QuietRoom()

    @Test func aSampleIsAMoveACaptureAndASolvedPosition() async throws {
        let player = room.player()
        player.playSample(of: .wood)
        try await eventually("it waits after the move") { room.pauses.count == 1 }
        #expect(room.events("play") == ["wood-move"])
        room.passTime()
        try await eventually("it plays to its end") { room.events("play").count == 3 }
        #expect(room.events("play") == ["wood-move", "wood-capture", "wood-solved"])
        #expect(room.pauses == [.milliseconds(400), .milliseconds(500)])
    }

    /// On the same set or another one.
    @Test(arguments: [SoundSet.felt, .marimba]) func anotherSampleTakesThePlaceOfTheFirst(next: SoundSet) async throws {
        var player: SoundPlayer? = room.player()
        player?.playSample(of: .felt)
        try await eventually("the first one waits") { room.pauses.count == 1 }
        player?.playSample(of: next)
        try await eventually("the second one waits") { room.pauses.count == 2 }
        #expect(room.events("stop") == ["felt-move"])
        try await finish(&player)
        let name = next.rawValue
        #expect(room.events("play") == ["felt-move", "\(name)-move", "\(name)-capture", "\(name)-solved"])
    }

    @Test func aSoundFromTheBoardEndsTheSample() async throws {
        var player: SoundPlayer? = room.player()
        player?.playSample(of: .felt)
        try await eventually("the sample waits") { room.pauses.count == 1 }
        player?.play(.check, from: .felt)
        try await eventually("the check sounds") { room.events("play").last == "felt-check" }
        #expect(room.events("stop") == ["felt-move"])
        try await finish(&player)
        #expect(room.events("play") == ["felt-move", "felt-check"])
    }

    /// Every tap in Settings is one, also those on other rows.
    @Test func aCueWithoutASoundLeavesTheSampleAlone() async throws {
        let player = room.player()
        player.playSample(of: .felt)
        player.play(.pickUp, from: .felt)
        try await eventually("the sample waits") { room.pauses.count == 1 }
        room.passTime()
        try await eventually("it plays to its end") { room.events("play").last == "felt-solved" }
        #expect(room.events("stop").isEmpty)
    }

    @Test func aSampleCanBeStoppedBetweenItsSounds() async throws {
        var player: SoundPlayer? = room.player()
        player?.playSample(of: .felt)
        player?.stopSample()
        try await eventually("the move is stopped") { room.events("stop") == ["felt-move"] }
        try await finish(&player)
        #expect(room.events("play") == ["felt-move"])
    }

    /// The last sound is the longest, and rings on when there is nothing left to play.
    @Test func aSampleCanBeStoppedDuringItsLastSound() async throws {
        let player = room.player()
        room.passTime()
        player.playSample(of: .marimba)
        try await eventually("the last one sounds") { room.events("play").last == "marimba-solved" }
        player.stopSample()
        try await eventually("it is stopped") { room.events("stop").contains("marimba-solved") }
    }

    /// A quick move comes while the one before still sounds.
    @Test func aSoundStartsFromItsBeginningAgain() async throws {
        let player = room.player()
        player.play(.move, from: .felt)
        player.play(.move, from: .felt)
        player.playSample(of: .felt)
        // Stops the move of the sample half way.
        player.playSample(of: .felt)
        try await eventually("all four have started") { room.events("play").count + room.events("resume").count == 4 }
        #expect(room.events("stop") == ["felt-move"])
        #expect(room.events("resume").isEmpty)
    }

    /// Leaving Settings must not cut off a move on the board.
    @Test func onlyASampleIsStopped() async throws {
        let player = room.player()
        player.play(.capture, from: .felt)
        player.stopSample()
        player.play(.check, from: .felt)
        try await eventually("both have sounded") { room.events("play") == ["felt-capture", "felt-check"] }
        #expect(room.events("stop").isEmpty)
    }

    @Test func theChosenSetIsReadyBeforeTheFirstSound() async throws {
        let settings = FeedbackSettings(defaults: nil)
        settings.soundSet = .marimba
        settings.playsHaptics = false
        let feedback = Feedback(settings: settings, sounds: room.player())
        try await eventually("all are ready") { room.events("ready").count == 5 }
        #expect(room.events("ready").allSatisfy { $0.hasPrefix("marimba-") })
        #expect(room.events("play").isEmpty)
        feedback.play(.move)
        try await eventually("the move sounds") { room.events("play") == ["marimba-move"] }
        // Nothing was opened twice.
        #expect(room.events("open").count == 5)
    }

    /// As in trial runs, which switch sounds off right after the start.
    @Test func nothingIsOpenedWhileSoundsAreOff() async throws {
        let settings = FeedbackSettings(defaults: nil)
        settings.playsHaptics = false
        let feedback = Feedback(settings: settings, sounds: room.player())
        settings.playsSounds = false
        feedback.play(.move)
        feedback.playSample(of: .plain)
        try await Task.sleep(for: .milliseconds(50))
        #expect(room.log.isEmpty)
    }

    /// Getting the other sounds ready takes longer than starting the one that the player waits for.
    @Test func aNewSetSoundsBeforeTheRestOfItIsReady() async throws {
        let player = room.player()
        player.prepare(.felt)
        player.playSample(of: .wood)
        let rest = ["wood-capture", "wood-check", "wood-solved", "wood-missed"]
        try await eventually("all are ready") { Set(room.events("ready")).isSuperset(of: rest) }
        let heard = try #require(room.log.firstIndex(of: "play wood-move"))
        for name in rest { #expect(try #require(room.log.firstIndex(of: "ready \(name)")) > heard) }

        // The next game has no loading left to wait for.
        let opened = room.events("open").count
        player.play(.missed, from: .wood)
        try await eventually("the game sounds") { room.events("play").last == "wood-missed" }
        #expect(room.events("open").count == opened)
    }

    /// The main thread does nothing but wait here, as while it draws a screen.
    @Test func theScreenCannotHoldUpASound() {
        let settings = FeedbackSettings(defaults: nil)
        settings.playsHaptics = false
        let feedback = Feedback(settings: settings, sounds: room.player())
        feedback.play(.move)
        #expect(room.firstSound.wait(timeout: .now() + 60) == .success)
        #expect(room.events("play") == ["felt-move"])
    }

    @Test func theChosenSetPlaysUnlessSoundsAreOff() async throws {
        let settings = FeedbackSettings(defaults: nil)
        settings.playsHaptics = false
        settings.playsSounds = false
        let feedback = Feedback(settings: settings, sounds: room.player())
        feedback.play(.move)
        feedback.playSample(of: .plain)
        settings.soundSet = .marimba
        settings.playsSounds = true
        feedback.play(.solved)
        // In the order of the calls, so the first two would be here by now.
        try await eventually("the last one sounds") { !room.events("play").isEmpty }
        #expect(room.events("play") == ["marimba-solved"])
    }

    /// The first sound can come before anything is ready, when sounds were off at the start.
    @Test func aSoundWaitsForNothingElse() async throws {
        let player = room.player()
        player.play(.solved, from: .felt)
        try await eventually("all others are ready") { room.events("ready").count == 4 }
        #expect(room.log.first { !$0.hasPrefix("open") } == "play felt-solved")
    }

    /// Silent when the device is, and mixed with the player's own music.
    @Test func theSessionIsAmbient() async throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        let player = room.player()
        player.prepare(.felt)
        try await eventually("the sounds are opened") { !room.events("open").isEmpty }
        #expect(session.category == .ambient)
    }

    /// Compressed files start late, and Settings plays three of these within a second.
    @Test(arguments: SoundSet.allCases) func theFilesStartAtOnceAndAreShort(set: SoundSet) throws {
        let bundle = Bundle(for: AppServices.self)
        for cue in FeedbackCue.allCases {
            guard let url = bundle.url(forResource: "\(set)-\(cue)", withExtension: "caf") else { continue }
            let file = try AVAudioFile(forReading: url)
            #expect(file.fileFormat.settings[AVFormatIDKey] as? UInt32 == kAudioFormatLinearPCM)
            #expect(Double(file.length) / file.fileFormat.sampleRate < 1.5, "\(url.lastPathComponent)")
        }
    }

    /// Lets all time pass, and waits until nothing of a sample is left that could still play.
    private func finish(_ player: inout SoundPlayer?) async throws {
        room.passTime()
        weak let left = player
        player = nil
        try await eventually("nothing is left to play") { left == nil }
    }
}

/// Stands in for the files, the speaker and the clock. It notes what would be heard, and time only passes when a test
/// says so.
private nonisolated final class QuietRoom: @unchecked Sendable {
    let firstSound = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var notes: [String] = []
    private var waits: [Duration] = []
    private var sleepers: [CheckedContinuation<Void, Never>] = []
    private var isTimePassing = false

    func player() -> SoundPlayer {
        SoundPlayer(bundle: Bundle(for: AppServices.self), open: { self.open($0) }, wait: { await self.wait($0) })
    }

    var log: [String] { lock.withLock { notes } }
    var pauses: [Duration] { lock.withLock { waits } }

    /// The names of the files that something happened to, such as "play".
    func events(_ what: String) -> [String] {
        log.map { $0.split(separator: " ") }.filter { $0[0] == what }.map { String($0[1]) }
    }

    func note(_ what: String, _ name: String) {
        lock.withLock { notes.append("\(what) \(name)") }
        if what == "play" { firstSound.signal() }
    }

    /// Ends every pause, from now on at once. A pause does not hear that its sample was stopped, because the real one
    /// can be over just before that.
    func passTime() {
        let sleepers = lock.withLock {
            isTimePassing = true
            defer { self.sleepers = [] }
            return self.sleepers
        }
        sleepers.forEach { $0.resume() }
    }

    private func open(_ url: URL) -> any Sound {
        let name = url.deletingPathExtension().lastPathComponent
        note("open", name)
        return QuietSound(name: name, room: self)
    }

    private func wait(_ duration: Duration) async {
        await withCheckedContinuation { sleeper in
            let isOver = lock.withLock {
                waits.append(duration)
                if !isTimePassing { sleepers.append(sleeper) }
                return isTimePassing
            }
            if isOver { sleeper.resume() }
        }
    }
}

/// Rings until it is stopped.
private nonisolated final class QuietSound: Sound {
    let name: String
    let room: QuietRoom
    private(set) var isPlaying = false
    var currentTime: TimeInterval = 0
    private var isReady = false

    init(name: String, room: QuietRoom) {
        self.name = name
        self.room = room
    }

    func prepareToPlay() -> Bool {
        if !isReady { room.note("ready", name) }
        isReady = true
        return true
    }

    func play() -> Bool {
        // The real one goes on where it was, also after a stop.
        room.note(currentTime == 0 ? "play" : "resume", name)
        currentTime = 0.1
        isPlaying = true
        return true
    }

    func stop() {
        room.note("stop", name)
        isPlaying = false
        isReady = false
    }
}
