import Observation

/// Lets the player leave a tip and thanks them for it.
@Observable
final class TipsViewModel {
    enum Step: Equatable {
        case choosing
        case buying(Tip.Size)
        case pending
        case failed
        case thanked
    }

    private(set) var tips: [Tip] = []

    @ObservationIgnored private let shop: any TipShop
    @ObservationIgnored private let feedback: any FeedbackPlaying
    private var lastStep = Step.choosing
    @ObservationIgnored private var receivedBefore = 0

    init(shop: any TipShop, feedback: any FeedbackPlaying) {
        self.shop = shop
        self.feedback = feedback
    }

    /// A tip that was waiting for approval may come in while the player looks on.
    var step: Step { lastStep == .pending && shop.received > receivedBefore ? .thanked : lastStep }

    var canTip: Bool { !tips.isEmpty }

    var supportDetail: String {
        shop.received > 0 ? "Thank you for your tip" : "It is free. A tip helps keep it going."
    }

    func load() async {
        tips = await shop.tips()
    }

    func buy(_ size: Tip.Size) async {
        if case .buying = lastStep { return }
        receivedBefore = shop.received
        lastStep = .buying(size)
        switch await shop.buy(size) {
        case .received:
            lastStep = .thanked
            feedback.play(.solved)
        case .pending: lastStep = .pending
        case .cancelled: lastStep = .choosing
        case .failed: lastStep = .failed
        }
    }

    /// Starts over, for the next time the player opens the tips.
    func reset() {
        if case .buying = lastStep { return }
        lastStep = .choosing
    }
}
