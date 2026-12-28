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
        window.beginTransition()
        try await eventually("the screen shows") { screen.viewIfLoaded?.window != nil && !navigation.isBusy }
        #expect(covered.isEmpty)

        navigation.pushViewController(UIViewController(), animated: true)
        window.beginTransition()
        #expect(covered == [true], "at the start of the way out")
        try await eventually("the other screen shows") { !navigation.isBusy }

        navigation.popViewController(animated: true)
        window.beginTransition()
        #expect(covered == [true], "the player may only pull the other screen aside to look")
        try await eventually("the way back ends") { covered == [true, false] }
    }

    /// A game allows no swipe back from the middle of the board. The screen on top of it does.
    @Test func theSwipeThatLeadsBackToAGameIsNotTurnedOffHalfway() async throws {
        guard #available(iOS 26, *) else { return }
        let game = UIHostingController(rootView: Color.clear.pieceDragsWinOverSwipingBack { _, _ in false })
        let navigation = UINavigationController(rootViewController: game)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
        window.rootViewController = navigation
        window.isHidden = false
        defer { window.isHidden = true }
        var works: Bool? { navigation.interactiveContentPopGestureRecognizer?.isEnabled }
        window.beginTransition()
        try await eventually("off on the game") { works == false }

        navigation.pushViewController(UIViewController(), animated: true)
        window.beginTransition()
        try await eventually("the other screen shows") { !navigation.isBusy }
        #expect(works == true)

        navigation.popViewController(animated: true)
        window.beginTransition()
        #expect(works == true, "it may be this very swipe")
        try await eventually("off again") { works == false }
    }
}

private extension UINavigationController {
    var isBusy: Bool { transitionCoordinator != nil }
}

private extension UIWindow {
    /// Lets a transition begin. It cannot end before the test waits for something.
    func beginTransition() {
        for _ in 1...3 { layoutIfNeeded() }
    }
}
