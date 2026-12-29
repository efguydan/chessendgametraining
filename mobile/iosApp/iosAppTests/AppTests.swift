@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

struct AppInfoTests {
    private let info = Bundle(for: AppServices.self).infoDictionary ?? [:]

    @Test func ratingLeadsToTheReviewPageOnceTheAppHasOne() {
        #expect(AppInfo.reviewPage() != nil)
        #expect(AppInfo.reviewPage(appStoreID: "") == nil)
        #expect(AppInfo.reviewPage(appStoreID: "1234567890")?.absoluteString
            == "https://apps.apple.com/app/id1234567890?action=write-review")
    }

    /// Without this text, iOS leaves "Save Image" out when the player shares the board.
    @Test func thePictureOfTheBoardCanBeSaved() throws {
        let reason = try #require(info["NSPhotoLibraryAddUsageDescription"] as? String)
        #expect(!reason.isEmpty)
    }

    @Test func thereIsOneWindow() throws {
        let manifest = try #require(info["UIApplicationSceneManifest"] as? [String: Any])
        #expect(manifest["UIApplicationSupportsMultipleScenes"] as? Bool == false)
    }
}

struct RootViewModelTests {
    @Test func followsTheLookAndNothingElse() async throws {
        let services = try AppServices.forTesting(engine: ScriptedEngine())
        let repository = services.graph.settingsRepository
        let model = RootViewModel(services: services)
        #expect(model.appearance == repository.settings.value.appearance)

        var themesBeforeChange: [AppTheme] = []
        let watching = Task { await model.observe { themesBeforeChange.append(model.appearance.theme) } }
        defer { watching.cancel() }
        repository.setSyncsProgress(false)
        // Time to hear about the first change on its own.
        try await Task.sleep(for: .milliseconds(50))
        #expect(themesBeforeChange.isEmpty)
        repository.setAppearance(AppearanceSettings(theme: .plum, mode: .dark, pieces: .soft))
        try await eventually("The new theme shows") { model.appearance.theme == .plum }
        #expect(themesBeforeChange == [.slate])
    }
}

struct ScreenAwakeTests {
    @Test func theDeviceLocksAgainAfterAWhile() async throws {
        var isOn = false
        let screen = ScreenAwake(limit: .milliseconds(50)) { isOn = $0 }
        screen.stayOn()
        #expect(isOn)
        try await eventually("the time is up") { !isOn }
        screen.stayOn()
        #expect(isOn)
    }

    @Test func aTouchStartsTheTimeAgain() async throws {
        var changes: [Bool] = []
        let limit = Duration.seconds(2)
        let screen = ScreenAwake(limit: limit) { changes.append($0) }
        screen.stayOn()
        try await Task.sleep(for: .milliseconds(200))
        let touched = ContinuousClock.now
        screen.stayOn()
        try await eventually("the time is up") { changes.last == false }
        #expect(ContinuousClock.now - touched >= limit)
        #expect(changes == [true, true, false])
    }

    @Test func leavingLetsTheDeviceLock() async throws {
        var changes: [Bool] = []
        let screen = ScreenAwake(limit: .milliseconds(50)) { changes.append($0) }
        screen.stayOn()
        screen.letLock()
        try await Task.sleep(for: .milliseconds(100))
        #expect(changes == [true, false])
    }
}
