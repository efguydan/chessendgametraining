@testable import Endgames
import SwiftUI
import Testing

/// When a game counts as covered by another screen, so that no premove is played unseen.
struct PresenceTests {
    @Test func aScreenIsCoveredUntilTheWayBackHasEnded() async throws {
        var covered: [Bool] = []
        let screen = UIHostingController(rootView: Color.clear.onCover { covered.append($0) })
        let navigation = UINavigationController(rootViewController: screen)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
        window.rootViewController = navigation
        window.isHidden = false
        defer { window.isHidden = true }
        /// Lets a transition begin. It cannot end before the test waits for something.
        func begin() {
            for _ in 1...3 { window.layoutIfNeeded() }
        }
        begin()
        try await eventually("the screen shows") { screen.viewIfLoaded?.window != nil && !navigation.isBusy }
        #expect(covered.isEmpty)

        navigation.pushViewController(UIViewController(), animated: true)
        begin()
        #expect(covered == [true], "at the start of the way out")
        try await eventually("the other screen shows") { !navigation.isBusy }

        navigation.popViewController(animated: true)
        begin()
        #expect(covered == [true], "the player may only pull the other screen aside to look")
        try await eventually("the way back ends") { covered == [true, false] }
    }
}

private extension UINavigationController {
    var isBusy: Bool { transitionCoordinator != nil }
}
