import Accessibility
import UIKit

/// A moment that the player can feel and hear.
nonisolated enum FeedbackCue: String, CaseIterable {
    case pickUp
    /// A move waits for the opponent's reply. It sounds when it is played.
    case premove
    case move
    case capture
    case check
    case solved
    case missed
}

protocol FeedbackPlaying {
    func play(_ cue: FeedbackCue)
    /// Lets the player hear what a set is like. The next sound ends it, and so does another sample.
    func playSample(of set: SoundSet)
    func stopSample()
    /// Speaks to VoiceOver users. Nothing interrupts it.
    func announce(_ text: String)
}

final class Feedback: FeedbackPlaying {
    private let settings: FeedbackSettings
    private let sounds: SoundPlayer
    private let selection = UISelectionFeedbackGenerator()
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let result = UINotificationFeedbackGenerator()

    init(settings: FeedbackSettings, sounds: SoundPlayer = SoundPlayer()) {
        self.settings = settings
        self.sounds = sounds
        // Once the app runs. iOS can start it long before the player opens it, but only up to there.
        Task { if settings.playsSounds { sounds.prepare(settings.soundSet) } }
    }

    func play(_ cue: FeedbackCue) {
        if settings.playsSounds { sounds.play(cue, from: settings.soundSet) }
        if settings.playsHaptics { tap(cue) }
    }

    func playSample(of set: SoundSet) {
        if settings.playsSounds { sounds.playSample(of: set) }
    }

    func stopSample() { sounds.stopSample() }

    private func tap(_ cue: FeedbackCue) {
        switch cue {
        case .pickUp: selection.selectionChanged()
        case .move, .premove: light.impactOccurred()
        case .capture: medium.impactOccurred()
        case .check: rigid.impactOccurred()
        case .solved: result.notificationOccurred(.success)
        case .missed: result.notificationOccurred(.warning)
        }
    }

    func announce(_ text: String) {
        var speech = AttributedString(text)
        speech.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(speech).post()
    }
}
