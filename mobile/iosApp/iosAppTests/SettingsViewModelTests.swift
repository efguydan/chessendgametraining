@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import SwiftUI
import Testing

struct SettingsViewModelTests {
    private let feedback = RecordingFeedback()
    private let services: AppServices

    init() throws {
        services = try .forTesting(engine: ScriptedEngine(), feedback: feedback)
    }

    private var saved: AppSettings { services.graph.settingsRepository.settings.value }

    @Test func looksChangeOneAtATime() {
        let model = SettingsViewModel(services: services)
        model.send(.theme(.plum))
        model.send(.mode(.light))
        model.send(.pieces(.classic))
        #expect(saved.appearance == AppearanceSettings(theme: .plum, mode: .light, pieces: .classic))
        #expect(model.state.appearance == saved.appearance)
    }

    @Test func practiceSettingsChangeOneAtATime() {
        let model = SettingsViewModel(services: services)
        model.send(.strength(.deepest))
        model.send(.tablebase(true))
        model.send(.movesToMate(true))
        model.send(.easyWins(.playOn))
        model.send(.repetition(false))
        model.send(.premoves(false))
        #expect(saved.practice == PracticeSettings(
            useTablebase: true, countsRepetition: false, searchDepth: OpponentStrength.deepest.depth,
            searchSeconds: 30, trivialPositions: .playOn, showsMovesToMate: true, allowsPremoves: false
        ))
        #expect(model.state.practice == saved.practice)
        #expect(model.state.strength == .deepest)
    }

    @Test func soundsAndHapticsAreKeptOnTheDevice() {
        let model = SettingsViewModel(services: services)
        model.send(.sounds(false))
        model.send(.haptics(false))
        #expect(!services.feedbackSettings.playsSounds)
        #expect(!services.feedbackSettings.playsHaptics)
        #expect(!model.state.playsSounds)
        #expect(!model.state.playsHaptics)
        #expect(!feedback.cues.contains(.move))

        model.send(.sounds(true))
        #expect(feedback.cues.last == .move)
    }

    @Test func aChosenSetIsKeptAndHeard() {
        let model = SettingsViewModel(services: services)
        #expect(model.state.soundSet == .felt)
        model.send(.soundSet(.marimba))
        #expect(services.feedbackSettings.soundSet == .marimba)
        #expect(model.state.soundSet == .marimba)
        #expect(feedback.samples == [.marimba])
        // To hear it once more.
        model.send(.soundSet(.marimba))
        #expect(feedback.samples == [.marimba, .marimba])
        #expect(!feedback.cues.contains(.move))
    }

    @Test func switchingSoundsOffStopsTheSample() {
        let model = SettingsViewModel(services: services)
        model.send(.soundSet(.wood))
        model.send(.haptics(false))
        #expect(feedback.samples == [.wood])
        model.send(.sounds(false))
        #expect(feedback.samples == [.wood, nil])
        #expect(model.state.soundSet == .wood)
    }

    /// From its first moment, and not when the next screen is there.
    @Test func leavingStopsTheSample() async throws {
        let (screen, window) = try await showSettings()
        defer { window.isHidden = true }
        #expect(feedback.samples.isEmpty)
        screen.beginAppearanceTransition(false, animated: true)
        try await eventually("the sample is stopped") { feedback.samples == [nil] }
        screen.endAppearanceTransition()
    }

    @Test func goingToAnotherAppStopsTheSample() async throws {
        let (screen, window) = try await showSettings()
        defer { window.isHidden = true }
        screen.rootView = AnyView(settingsScreen(.inactive))
        try await eventually("the sample is stopped") { feedback.samples == [nil] }
        // Once is enough.
        screen.rootView = AnyView(settingsScreen(.background))
        try await Task.sleep(for: .milliseconds(50))
        #expect(feedback.samples == [nil])
    }

    private func settingsScreen(_ phase: ScenePhase) -> some View {
        SettingsScreen(services: services).environment(\.scenePhase, phase)
    }

    private func showSettings() async throws -> (UIHostingController<AnyView>, UIWindow) {
        let screen = UIHostingController(rootView: AnyView(settingsScreen(.active)))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        let container = UIViewController()
        container.addChild(screen)
        container.view.addSubview(screen.view)
        screen.didMove(toParent: container)
        window.rootViewController = container
        window.isHidden = false
        window.layoutIfNeeded()
        try await eventually("the screen is there") { screen.view.window != nil && !screen.children.isEmpty }
        return (screen, window)
    }

    @Test func changesFromElsewhereShow() async throws {
        let model = SettingsViewModel(services: services)
        let watching = Task { await model.observe() }
        defer { watching.cancel() }
        services.graph.settingsRepository.setSyncsProgress(false)
        try await eventually("The switch follows the setting") { !model.state.syncsProgress }
    }

    @Test func syncSaysWhenThereIsNoICloud() {
        var isAvailable = false
        let model = SettingsViewModel(services: services) { isAvailable }
        #expect(model.state.syncDetail == "Needs iCloud to be on for this device")
        isAvailable = true
        model.send(.sync(true))
        #expect(model.state.syncDetail == "Progress on all your Apple devices")
    }

    @Test func resettingClearsProgress() async throws {
        let puzzle = "7k/8/5KQ1/8/8/8/8/8 w - - 0 1"
        let store = try services.graph.practiceStoreFactory.create(
            challenge: Challenge(fen: puzzle, goal: .checkmate, mateIn: nil, moveLimit: nil), player: nil,
            recordsResult: true
        )
        defer { store.dispose() }
        store.onAction(PracticeUiAction.Begin.shared)
        store.onAction(PracticeUiAction.Play(move: Move(from: Square("g6"), to: Square("g7"), promotion: nil)))
        let progress = services.graph.progressRepository.progress
        try await eventually("The mate is recorded") { progress.value.attempt(at: puzzle) != nil }

        SettingsViewModel(services: services).send(.resetProgress)
        #expect(progress.value.attempt(at: puzzle) == nil)
    }

    @Test func theWarningSaysWhichDevicesAreReset() {
        let model = SettingsViewModel(services: services)
        #expect(model.state.resetWarning.contains("all your devices"))
        model.send(.sync(false))
        #expect(model.state.resetWarning.contains("on this device."))
        #expect(model.state.resetWarning.contains("the results in iCloud come back"))
    }

    @Test func solvedPositionsAreCounted() throws {
        let solved = try AppServices.forTesting(engine: ScriptedEngine(), solving: ["lucena": [0, 3]])
        #expect(SettingsViewModel(services: solved).state.solvedCount == 2)

        var state = SettingsViewModel(services: services).state
        #expect(state.progressDetail == "No positions solved yet")
        state.solvedCount = 1
        #expect(state.progressDetail == "1 position solved")
        state.solvedCount = 12
        #expect(state.progressDetail == "12 positions solved")
    }
}

struct SoundSetTests {
    @Test func everySetHasItsNameAndLine() {
        #expect(SoundSet.allCases.map(\.name) == ["Felt", "Wood", "Marimba", "Plain"])
        #expect(SoundSet.allCases.map(\.meaning) == [
            "Soft taps, gentle chimes", "Pieces on a wooden board", "Warm, round notes", "Short and simple"
        ])
    }

    @Test(arguments: SoundSet.allCases) func everyMomentThatChangesTheBoardHasASound(set: SoundSet) {
        let bundle = Bundle(for: AppServices.self)
        let silent = FeedbackCue.allCases.filter { cue in
            bundle.url(forResource: "\(set.rawValue)-\(cue.rawValue)", withExtension: "caf") == nil
        }
        #expect(silent == [.pickUp, .premove])
    }
}

struct OpponentStrengthTests {
    @Test func theDefaultIsStrong() throws {
        // Straight from the shared code, because services for testing change the settings.
        let services = try AppServices(
            engine: ScriptedEngine(), feedback: RecordingFeedback(),
            storageDirectory: .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory),
            bundle: Bundle(for: AppServices.self)
        )
        let settings = services.graph.settingsRepository.settings.value.practice
        #expect(OpponentStrength(settings) == .strong)
        #expect(OpponentStrength.strong.depth == settings.searchDepth)
        #expect(OpponentStrength.strong.seconds == settings.searchSeconds)
    }

    @Test func anySavedTimeHasAStrength() {
        let strengths = [1, 4, 10, 15, 30, 99].map { OpponentStrength(settings(depth: 20, seconds: $0)) }
        #expect(strengths == [.quick, .quick, .strong, .strong, .deepest, .deepest])
    }

    @Test func everyStrengthReadsBackAsItself() {
        for strength in OpponentStrength.allCases {
            #expect(OpponentStrength(settings(depth: strength.depth, seconds: strength.seconds)) == strength)
        }
    }

    @Test func theMeaningIsInWords() {
        #expect(OpponentStrength.allCases.map(\.meaning) == [
            "Thinks for up to 1 second", "Thinks for up to 10 seconds", "Thinks for up to 30 seconds"
        ])
    }

    private func settings(depth: Int32, seconds: Int32) -> PracticeSettings {
        PracticeSettings(
            useTablebase: true, countsRepetition: true, searchDepth: depth, searchSeconds: seconds,
            trivialPositions: .ask, showsMovesToMate: false, allowsPremoves: true
        )
    }
}

struct FeedbackSettingsTests {
    @Test func choicesAreKept() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = FeedbackSettings(defaults: defaults)
        #expect(settings.playsSounds && settings.playsHaptics)
        settings.playsSounds = false
        #expect(!FeedbackSettings(defaults: defaults).playsSounds)
        #expect(FeedbackSettings(defaults: defaults).playsHaptics)
    }

    /// Also for people who had the app before there were sets.
    @Test func everybodyWhoNeverChoseHearsFelt() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        #expect(FeedbackSettings(defaults: defaults).soundSet == .felt)
        defaults.set(false, forKey: "playsSounds")
        defaults.set(true, forKey: "playsHaptics")
        let settings = FeedbackSettings(defaults: defaults)
        #expect(settings.soundSet == .felt)
        settings.playsSounds = true
        // So that a later version can still change the default.
        #expect(defaults.object(forKey: "chosenSoundSet") == nil)

        settings.soundSet = .plain
        #expect(FeedbackSettings(defaults: defaults).soundSet == .plain)
        settings.soundSet = .felt
        #expect(defaults.string(forKey: "chosenSoundSet") == "felt")
        defaults.set("harpsichord", forKey: "chosenSoundSet")
        #expect(FeedbackSettings(defaults: defaults).soundSet == .felt)
        #expect(defaults.string(forKey: "chosenSoundSet") == "harpsichord")
    }

    /// The system puts them into `UserDefaults`, where a release build would find them.
    @Test func launchArgumentsAreNoSavedChoice() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.setVolatileDomain(["sound": "NO", "soundSet": "wood"], forName: UserDefaults.argumentDomain)
        defer { defaults.removeVolatileDomain(forName: UserDefaults.argumentDomain) }
        #expect(defaults.string(forKey: "soundSet") == "wood")

        let settings = FeedbackSettings(defaults: defaults)
        #expect(settings.playsSounds && settings.soundSet == .felt)
    }

    @Test func trialRunsCanBeSilent() throws {
        let services = try AppServices.forTesting(engine: ScriptedEngine())
        LaunchOptions(arguments: ["Endgames", "-sound", "off"]).apply(to: services)
        #expect(!services.feedbackSettings.playsSounds)
        #expect(services.feedbackSettings.playsHaptics)
    }

    @Test func trialRunsCanHaveOtherSounds() throws {
        let services = try AppServices.forTesting(engine: ScriptedEngine())
        LaunchOptions(arguments: ["Endgames", "-soundSet", "harpsichord"]).apply(to: services)
        #expect(services.feedbackSettings.soundSet == .felt)
        LaunchOptions(arguments: ["Endgames", "-soundSet", "wood"]).apply(to: services)
        #expect(services.feedbackSettings.soundSet == .wood)
    }

    @Test func trialRunsCanChangeOneSetting() throws {
        let services = try AppServices.forTesting(engine: ScriptedEngine())
        let repository = services.graph.settingsRepository
        let before = repository.settings.value.practice
        #expect(before.allowsPremoves)
        LaunchOptions(arguments: ["Endgames", "-premoves", "off"]).apply(to: services)
        #expect(repository.settings.value.practice == before.with(allowsPremoves: false))
    }
}
