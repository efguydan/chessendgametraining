import AVFoundation

/// Plays the sound for a cue from a bundled file named after it, such as `capture.caf`. A cue without a file is silent.
///
/// The files are uncompressed, so they start at once. An actor, because opening files and waking the speaker would
/// hold up the screen.
actor SoundPlayer {
    private let bundle: Bundle
    private lazy var players = load()

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    /// Gets the sounds ready, so the first one is not late.
    func prepare() {
        players.values.forEach { $0.prepareToPlay() }
    }

    func play(_ cue: FeedbackCue) {
        guard let player = players[cue] else { return }
        player.currentTime = 0
        player.play()
    }

    private func load() -> [FeedbackCue: AVAudioPlayer] {
        // Respects the silent switch and mixes with whatever the player is listening to.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        var players: [FeedbackCue: AVAudioPlayer] = [:]
        for cue in FeedbackCue.allCases {
            guard let url = bundle.url(forResource: cue.rawValue, withExtension: "caf") else { continue }
            players[cue] = try? AVAudioPlayer(contentsOf: url)
        }
        return players
    }
}
