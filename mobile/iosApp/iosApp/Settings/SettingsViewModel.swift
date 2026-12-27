@preconcurrency import EndgameCore
import Foundation
import Observation

/// Shows and changes the player's settings, which live in the shared code, and the device's own.
@Observable
final class SettingsViewModel {
    private(set) var state: SettingsScreenState

    @ObservationIgnored private let services: AppServices
    @ObservationIgnored private let isCloudAvailable: () -> Bool

    init(
        services: AppServices,
        isCloudAvailable: @escaping () -> Bool = { FileManager.default.ubiquityIdentityToken != nil }
    ) {
        self.services = services
        self.isCloudAvailable = isCloudAvailable
        state = Self.state(services, isCloudAvailable: isCloudAvailable())
    }

    /// Follows changes from elsewhere until the task is cancelled, such as progress that arrives from iCloud.
    func observe() async {
        let graph = services.graph
        let tasks = [
            Task { for await _ in graph.settingsRepository.settings { refresh() } },
            Task { for await _ in graph.progressRepository.progress { refresh() } },
            Task {
                for await _ in NotificationCenter.default.notifications(named: .NSUbiquityIdentityDidChange)
                    .map({ _ in }) { refresh() }
            }
        ]
        await withTaskCancellationHandler {
            for task in tasks { await task.value }
        } onCancel: {
            tasks.forEach { $0.cancel() }
        }
    }

    func send(_ action: SettingsAction) {
        let repository = services.graph.settingsRepository
        let practice = state.practice
        let look = state.appearance
        services.feedback.play(.pickUp)

        switch action {
        case .theme(let theme):
            repository.setAppearance(AppearanceSettings(theme: theme, mode: look.mode, pieces: look.pieces))
        case .mode(let mode):
            repository.setAppearance(AppearanceSettings(theme: look.theme, mode: mode, pieces: look.pieces))
        case .pieces(let pieces):
            repository.setAppearance(AppearanceSettings(theme: look.theme, mode: look.mode, pieces: pieces))

        case .strength(let strength):
            repository.setPractice(practice.with(searchDepth: strength.depth, searchSeconds: strength.seconds))
        case .premoves(let isOn): repository.setPractice(practice.with(allowsPremoves: isOn))
        case .tablebase(let isOn): repository.setPractice(practice.with(useTablebase: isOn))
        case .movesToMate(let isOn): repository.setPractice(practice.with(showsMovesToMate: isOn))
        case .easyWins(let choice): repository.setPractice(practice.with(trivialPositions: choice))
        case .repetition(let isOn): repository.setPractice(practice.with(countsRepetition: isOn))

        case .sounds(let isOn):
            services.feedbackSettings.playsSounds = isOn
            // Lets the player hear what they turned on.
            if isOn { services.feedback.play(.move) }
        case .haptics(let isOn):
            services.feedbackSettings.playsHaptics = isOn
            if isOn { services.feedback.play(.pickUp) }

        case .sync(let isOn): repository.setSyncsProgress(isOn)
        case .resetProgress:
            services.graph.progressRepository.reset()
            services.feedback.announce("Progress reset")
        }
        refresh()
    }

    private func refresh() {
        let next = Self.state(services, isCloudAvailable: isCloudAvailable())
        if next != state { state = next }
    }

    private static func state(_ services: AppServices, isCloudAvailable: Bool) -> SettingsScreenState {
        let graph = services.graph
        let settings = graph.settingsRepository.settings.value
        let progress = graph.progressRepository.progress.value
        return SettingsScreenState(
            appearance: settings.appearance,
            practice: settings.practice,
            playsSounds: services.feedbackSettings.playsSounds,
            playsHaptics: services.feedbackSettings.playsHaptics,
            syncsProgress: settings.syncsProgress,
            isCloudAvailable: isCloudAvailable,
            solvedCount: graph.positionCatalog.categories.reduce(0) { $0 + Int(progress.solvedCount(in: $1)) }
        )
    }
}

extension PracticeSettings {
    /// A copy with some values changed. Kotlin's own `copy` needs every value from Swift.
    func with(
        useTablebase: Bool? = nil, countsRepetition: Bool? = nil, searchDepth: Int32? = nil,
        searchSeconds: Int32? = nil, trivialPositions: TrivialPositions? = nil, showsMovesToMate: Bool? = nil,
        allowsPremoves: Bool? = nil
    ) -> PracticeSettings {
        PracticeSettings(
            useTablebase: useTablebase ?? self.useTablebase,
            countsRepetition: countsRepetition ?? self.countsRepetition,
            searchDepth: searchDepth ?? self.searchDepth,
            searchSeconds: searchSeconds ?? self.searchSeconds,
            trivialPositions: trivialPositions ?? self.trivialPositions,
            showsMovesToMate: showsMovesToMate ?? self.showsMovesToMate,
            allowsPremoves: allowsPremoves ?? self.allowsPremoves
        )
    }
}
