import AVFoundation

/// Plays the sounds of a set. Each comes from a bundled file named after both, such as `felt-capture.caf`. A cue
/// without a file is silent.
///
/// It does what it is asked in that order, and at once, also while the screen is still drawing. An actor, because
/// opening files and waking the speaker would hold up the screen. The files are uncompressed, so they start without a
/// delay.
actor SoundPlayer {
    private enum Request {
        case prepare(SoundSet)
        case play(FeedbackCue, SoundSet)
        case sample(SoundSet)
        case stopSample
    }

    private nonisolated let requests: AsyncStream<Request>.Continuation
    private let bundle: Bundle
    private let open: @Sendable (URL) -> (any Sound)?
    private let wait: @Sendable (Duration) async throws -> Void

    /// What follows the move, and how long after the sound before.
    private static let restOfSample: [(Duration, FeedbackCue)] = [
        (.milliseconds(400), .capture), (.milliseconds(500), .solved)
    ]

    private var set: SoundSet?
    /// Of this set only.
    private var sounds: [FeedbackCue: any Sound] = [:]
    /// What is left of the last sample. Stays when nothing is left, because its last sound rings on.
    private var sample: Task<Void, Never>?

    /// - Parameters:
    ///   - open: Opens a file. Tests listen in here.
    ///   - wait: Waits between the sounds of a sample.
    init(
        bundle: Bundle = .main,
        open: @escaping @Sendable (URL) -> (any Sound)? = { try? AVAudioPlayer(contentsOf: $0) },
        wait: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.bundle = bundle
        self.open = open
        self.wait = wait
        let (stream, requests) = AsyncStream.makeStream(of: Request.self)
        self.requests = requests
        Task(priority: .userInitiated) { [weak self] in
            for await request in stream { await self?.follow(request) }
        }
    }

    deinit { requests.finish() }

    /// Gets a set ready, so that its first sound is not late.
    nonisolated func prepare(_ set: SoundSet) { requests.yield(.prepare(set)) }

    /// Ends a sample, if the cue has a sound.
    nonisolated func play(_ cue: FeedbackCue, from set: SoundSet) { requests.yield(.play(cue, set)) }

    /// Plays a move, a capture and a solved position, in the place of the sample before.
    nonisolated func playSample(of set: SoundSet) { requests.yield(.sample(set)) }

    nonisolated func stopSample() { requests.yield(.stopSample) }

    private func follow(_ request: Request) {
        switch request {
        case .prepare(let set):
            choose(set)
        case .play(let cue, let set):
            choose(set)
            guard sounds[cue] != nil else { return }
            endSample()
            start(cue)
        case .sample(let set):
            endSample()
            choose(set)
            start(.move)
            sample = Task {
                for (pause, cue) in Self.restOfSample {
                    try? await wait(pause)
                    // Also when the end came just after the pause.
                    if Task.isCancelled { return }
                    start(cue)
                }
            }
        case .stopSample:
            return endSample()
        }
        // Only now, because this takes longer than starting a sound.
        for sound in FeedbackCue.allCases.compactMap({ sounds[$0] }) where !sound.isPlaying { sound.prepareToPlay() }
    }

    private func choose(_ set: SoundSet) {
        guard set != self.set else { return }
        endSample()
        // Respects the silent switch and mixes with whatever the player is listening to.
        if self.set == nil { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        self.set = set
        sounds = [:]
        for cue in FeedbackCue.allCases {
            guard let url = bundle.url(forResource: "\(set.rawValue)-\(cue.rawValue)", withExtension: "caf")
            else { continue }
            sounds[cue] = open(url)
        }
    }

    private func start(_ cue: FeedbackCue) {
        guard let sound = sounds[cue] else { return }
        sound.currentTime = 0
        sound.play()
    }

    private func endSample() {
        guard let sample else { return }
        sample.cancel()
        self.sample = nil
        // Not `pause`, which keeps the next sound waiting.
        for sound in sounds.values where sound.isPlaying { sound.stop() }
    }
}

/// A sound from a file. Tests have silent ones.
nonisolated protocol Sound: AnyObject {
    var isPlaying: Bool { get }
    var currentTime: TimeInterval { get set }

    /// Makes `play` start faster.
    @discardableResult func prepareToPlay() -> Bool
    @discardableResult func play() -> Bool
    func stop()
}

extension AVAudioPlayer: nonisolated Sound {}
