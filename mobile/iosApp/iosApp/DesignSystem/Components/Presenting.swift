import CoreTransferable
import LinkPresentation
import UIKit

/// What SwiftUI leaves out about sheets that are up at the same time as something else. The app has one window.
extension UIApplication {
    private var rootController: UIViewController? {
        connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
    }

    /// Something is in front of the screen, such as a sheet or a question, or is still on its way out.
    var isPresenting: Bool { rootController?.presentedViewController != nil }

    /// Shares an item from above a sheet. `ShareLink` presents from the screen, which cannot present anything while the
    /// sheet is up.
    func share(_ item: some Transferable, title: String) {
        guard var top = rootController else { return }
        while let next = top.presentedViewController { top = next }
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.iconProvider = NSItemProvider(item)
        let configuration = UIActivityItemsConfiguration(itemProviders: [NSItemProvider(item)])
        configuration.perItemMetadataProvider = { _, key in key == .linkPresentationMetadata ? metadata : nil }
        let activities = UIActivityViewController(activityItemsConfiguration: configuration)
        // Only a wide window of an iPad shows it as a popover, which has to come from somewhere.
        activities.popoverPresentationController?.sourceView = top.view
        top.present(activities, animated: true)
    }
}

private extension NSItemProvider {
    convenience init(_ item: some Transferable) {
        self.init()
        register(item)
    }
}
