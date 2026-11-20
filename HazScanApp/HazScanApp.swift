import HazScanCore
import HazScanUI
import SwiftUI

@main
struct HazScanApp: App {
    private let store = Result { try DataStore.bundled() }

    var body: some Scene {
        WindowGroup {
            switch store {
            case .success(let store):
                RootView(model: AppModel(store: store))
            case .failure(let error):
                ContentUnavailableView(
                    "Reference data failed to load",
                    systemImage: "exclamationmark.triangle.fill",
                    description: Text(error.localizedDescription)
                )
            }
        }
    }
}
