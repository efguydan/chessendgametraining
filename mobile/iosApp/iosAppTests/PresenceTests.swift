@testable import Endgames
import SwiftUI
import Testing

/// When a game counts as covered by another screen, so that no premove is played unseen.
struct PresenceTests {
    @Test func aScreenIsCoveredUntilTheWayBackHasEnded() async throws {
        var covered: [Bool] = []
        var isGone = false
        var wasGoneWhenTold: Bool?
        let screen = Screen(rootView: AnyView(Color.clear.onCover {
            covered.append($0)
            if $0 { wasGoneWhenTold = isGone }
        }))
        screen.onGone = { isGone = true }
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
        // In a running app, SwiftUI tells a window without a scene a moment later.
        try await eventually("the screen is covered") { covered == [true] }
        #expect(wasGoneWhenTold == false, "on the way out, and not at its end")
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

private final class Screen: UIHostingController<AnyView> {
    var onGone: () -> Void = {}

    override func viewDidDisappear(_ animated: Bool) {
        onGone()
        super.viewDidDisappear(animated)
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
