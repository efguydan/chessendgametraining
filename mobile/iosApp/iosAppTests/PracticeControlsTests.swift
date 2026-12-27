@testable import Endgames
import CoreText
import SwiftUI
import Testing

/// Views whose size decides whether the player can read them.
struct PracticeControlsTests {
    /// From half an iPad's narrowest window to a phone on its side.
    @Test(arguments: [88, 143, 161, 170, 320] as [CGFloat])
    func theButtonThatClearsPremovesIsNeverCutOff(width: CGFloat) throws {
        // Tests that run outside the app do not have its fonts yet.
        let bundle = Bundle(for: AppServices.self)
        for file in try #require(bundle.urls(forResourcesWithExtension: "ttf", subdirectory: nil)) {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
        let font = try #require(UIFont(name: FigtreeWeight.bold.fontName, size: 16))
        // Its margins, the cross and the space after it.
        let room = width - 2 * Spacing.small - 13 - 7
        let lines = HoldButton.lines(width: width, .large)
        for text in ["Clear premove", "Clear 3 premoves", "Clear 12 premoves"] {
            // A line breaks between words, so the longest one has to fit.
            let parts = lines == 1 ? [text] : ["Clear 12", "premoves"]
            for part in parts {
                let needed = (part as NSString).size(withAttributes: [.font: font]).width
                #expect(needed * HoldButton.smallestScale <= room, "\(part) in \(width) points")
            }
        }
    }

    /// The strip has to follow its own growth, for moves and for premoves.
    @Test(arguments: [(1, 8), (8, 1), (5, 4)]) func whatIsNewAtTheEndIsInView(moves: Int, premoves: Int) async throws {
        let strip = StripModel()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 80))
        window.isHidden = false
        defer { window.isHidden = true }

        func hiddenWidth() async throws -> CGFloat {
            try await Task.sleep(for: .milliseconds(400))
            window.layoutIfNeeded()
            let scroll = try #require(window.firstScrollView)
            return scroll.contentSize.width - scroll.bounds.maxX
        }

        window.rootViewController = UIHostingController(rootView: StripHost(model: strip))
        for count in 1...moves + premoves {
            if count <= moves { strip.addMove(Int32(count)) } else { strip.addPremove(Int32(count)) }
            #expect(try await abs(hiddenWidth()) < 1, "\(count) of \(moves) moves and \(premoves) premoves")
        }
        // The same strip on a screen that opens with it.
        window.rootViewController = UIHostingController(rootView: StripHost(model: strip))
        #expect(try await abs(hiddenWidth()) < 1)
    }
}

@Observable private final class StripModel {
    private(set) var moves: [MoveStripItem] = []
    private(set) var premoves: [PremoveItem] = []

    func addMove(_ id: Int32) {
        moves.append(.init(id: id, number: "\(id).", san: "Rd\(id)", spoken: "", isPlayed: true, alternatives: []))
    }

    func addPremove(_ id: Int32) {
        premoves.append(.init(id: .init(value: id), san: "Rd\(id)", spoken: ""))
    }
}

private struct StripHost: View {
    let model: StripModel

    var body: some View {
        MoveStrip(
            moves: model.moves, currentMove: model.moves.last?.id, premoves: model.premoves, canStepBack: true,
            canStepForward: false, onStep: { _ in }
        )
    }
}

private extension UIView {
    var firstScrollView: UIScrollView? {
        self as? UIScrollView ?? subviews.lazy.compactMap(\.firstScrollView).first
    }
}
