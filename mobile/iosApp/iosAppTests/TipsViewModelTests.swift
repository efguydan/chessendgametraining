@testable import Endgames
import Foundation
import Observation
import Testing

@Observable
final class FakeTipShop: TipShop {
    var received = 0
    var result = TipResult.received
    var stock = Tip.Size.allCases.map { Tip(size: $0, name: "\($0.rawValue) tip", price: "€1") }

    func tips() async -> [Tip] { stock }

    func buy(_ size: Tip.Size) async -> TipResult {
        if result == .received { received += 1 }
        return result
    }
}

struct TipsViewModelTests {
    private let shop = FakeTipShop()
    private let feedback = RecordingFeedback()

    private func model() async -> TipsViewModel {
        let model = TipsViewModel(shop: shop, feedback: feedback)
        await model.load()
        return model
    }

    @Test func withoutProductsThereIsNoTipButton() async {
        shop.stock = []
        #expect(await !model().canTip)
    }

    @Test func aTipIsThankedFor() async {
        let model = await model()
        #expect(model.canTip)
        #expect(model.supportDetail == "It is free. A tip helps keep it going.")
        await model.buy(.medium)
        #expect(model.step == .thanked)
        #expect(feedback.cues == [.solved])
        #expect(model.supportDetail == "Thank you for your tip")

        model.reset()
        #expect(model.step == .choosing)
    }

    @Test(arguments: [(TipResult.cancelled, TipsViewModel.Step.choosing), (.pending, .pending), (.failed, .failed)])
    func otherEndingsAreNotThankedFor(result: TipResult, step: TipsViewModel.Step) async {
        shop.result = result
        let model = await model()
        await model.buy(.small)
        #expect(model.step == step)
        #expect(feedback.cues.isEmpty)
        #expect(shop.received == 0)
    }

    @Test func aTipThatIsApprovedLaterIsThankedFor() async {
        shop.result = .pending
        let model = await model()
        await model.buy(.large)
        shop.received += 1
        #expect(model.step == .thanked)
    }

    @Test func theProductsMatchTheStoreKitFile() {
        #expect(Tip.Size.allCases.map(\.productID) == [
            "me.efedaniel.chessendgames.tip.small", "me.efedaniel.chessendgames.tip.medium",
            "me.efedaniel.chessendgames.tip.large"
        ])
    }
}
