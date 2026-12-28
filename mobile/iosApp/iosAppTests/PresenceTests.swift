@testable import Endgames
import SwiftUI
import Testing

/// When a game counts as covered by another screen, so that no premove is played unseen.
struct PresenceTests {
    /// The steps of a transition, as a navigation bar's controller takes them.
    @Test func aScreenIsCoveredUntilTheWayBackHasEnded() throws {
        var covered: [Bool] = []
        let screen = UIHostingController(rootView: Color.clear.onCover { covered.append($0) })
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 600))
        let parent = UIViewController()
        window.rootViewController = parent
        window.isHidden = false
        defer { window.isHidden = true }
        parent.addChild(screen)
        screen.view.frame = parent.view.bounds
        parent.view.addSubview(screen.view)
        screen.didMove(toParent: parent)
        window.layoutIfNeeded()
        func change(toVisible isVisible: Bool, isComplete: Bool = true) {
            screen.beginAppearanceTransition(isVisible, animated: true)
            window.layoutIfNeeded()
            if isComplete { screen.endAppearanceTransition() }
            window.layoutIfNeeded()
        }
        #expect(covered.isEmpty)
        change(toVisible: false, isComplete: false)
        #expect(covered == [true], "at the start of the way out")
        screen.endAppearanceTransition()

        change(toVisible: true, isComplete: false)
        #expect(covered == [true], "the player only looks, or is on the way")
        change(toVisible: false)
        #expect(covered == [true])

        change(toVisible: true)
        #expect(covered == [true, false])
    }
}
