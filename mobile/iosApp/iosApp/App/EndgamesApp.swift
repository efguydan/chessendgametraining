import SwiftUI

@main
struct EndgamesApp: App {
    private let services: AppServices?
    private let options = LaunchOptions()

    init() {
        // Tests make their own services.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            services = nil
            return
        }
        do {
            let services = try AppServices(storageDirectory: options.storageDirectory, rehearsal: options.rehearsal())
            options.apply(to: services)
            self.services = services
        } catch {
            fatalError("The bundled positions cannot be read: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            if let services {
                RootView(services: services, path: options.path(in: services.graph))
            }
        }
    }
}
