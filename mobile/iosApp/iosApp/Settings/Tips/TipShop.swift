import Observation
import StoreKit
import UIKit

/// A tip the player can leave. It unlocks nothing.
struct Tip: Identifiable, Equatable {
    enum Size: String, CaseIterable {
        case small, medium, large

        var productID: String { "me.efedaniel.chessendgames.tip.\(rawValue)" }
    }

    let size: Size
    let name: String
    /// As the store shows it to this player, such as "€1.99".
    let price: String

    var id: Size { size }
}

enum TipResult {
    case received
    /// Somebody else has to approve it first, such as a parent.
    case pending
    case cancelled
    /// The App Store took the tip, but its answer could not be checked. The player may have been charged.
    case unverified
    case failed
}

protocol TipShop: AnyObject {
    /// How many tips have come in since the app started, including those that were approved later.
    var received: Int { get }

    /// From small to large. Empty when the store has none or cannot be reached.
    func tips() async -> [Tip]
    func buy(_ size: Tip.Size) async -> TipResult
}

/// Sells tips through the App Store. Make it when the app starts, so no tip that arrives late is missed.
@Observable
final class StoreKitTipShop: TipShop {
    private(set) var received = 0

    @ObservationIgnored private var products: [Tip.Size: Product] = [:]
    @ObservationIgnored private var lateTips: Task<Void, Never>?

    init() {
        lateTips = Task { [weak self] in
            for await update in Transaction.updates {
                await Self.finish(update)
                // A refund arrives here too.
                if case .verified(let tip) = update, tip.revocationDate == nil { self?.received += 1 }
            }
        }
    }

    deinit { lateTips?.cancel() }

    func tips() async -> [Tip] {
        guard AppStore.canMakePayments else { return [] }
        if products.isEmpty {
            let found = (try? await Product.products(for: Tip.Size.allCases.map(\.productID))) ?? []
            for size in Tip.Size.allCases { products[size] = found.first { $0.id == size.productID } }
        }
        return Tip.Size.allCases.compactMap { size in
            products[size].map { Tip(size: size, name: $0.displayName, price: $0.displayPrice) }
        }
    }

    func buy(_ size: Tip.Size) async -> TipResult {
        guard let product = products[size], let scene = Self.activeScene else { return .failed }
        do {
            switch try await product.purchase(confirmIn: scene) {
            case .success(let transaction):
                await Self.finish(transaction)
                guard case .verified = transaction else { return .unverified }
                received += 1
                return .received
            case .pending: return .pending
            case .userCancelled: return .cancelled
            @unknown default: return .failed
            }
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed
        }
    }

    /// Tells the App Store that the app is done with a tip, or it would bring it up at every start. That goes for one
    /// that could not be checked too: a tip unlocks nothing, so there is nothing to hold back.
    private static func finish(_ transaction: VerificationResult<Transaction>) async {
        await transaction.unsafePayloadValue.finish()
    }

    private static var activeScene: UIScene? {
        let scenes = UIApplication.shared.connectedScenes
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}
