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

    @Test(arguments: [
        (TipResult.cancelled, TipsViewModel.Step.choosing), (.pending, .pending), (.unverified, .unverified),
        (.failed, .failed)
    ])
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

    @Test func nobodyIsAskedToPayAgainWhenTheyMayHavePaid() async throws {
        let model = await model()
        shop.result = .unverified
        await model.buy(.small)
        let note = try #require(model.note)
        #expect(note.contains("you may have been charged"))
        #expect(!note.contains("again"))
        #expect(model.isDone)

        shop.result = .failed
        await model.buy(.small)
        #expect(model.note?.contains("try again") == true)
        #expect(!model.isDone)
    }

    /// Reads the file from the source folder, which a simulator can do. It is not part of the app.
    @Test func theProductsMatchTheStoreKitFile() throws {
        struct Store: Decodable {
            struct Product: Decodable {
                let productID: String
                let type: String
            }

            let products: [Product]
        }
        let file = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../Configuration/Tips.storekit").standardizedFileURL
        let products = try JSONDecoder().decode(Store.self, from: Data(contentsOf: file)).products
        #expect(products.map(\.productID) == Tip.Size.allCases.map(\.productID))
        #expect(products.allSatisfy { $0.type == "Consumable" })
    }
}
