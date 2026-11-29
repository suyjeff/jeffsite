import SwiftUI

@main
struct ScaleApp: App {
    @State private var store = WeightStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
                // The app is a white appliance; its materials and shadows are
                // drawn for one lighting condition.
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                // Warm the haptic engine before the first touch so the first tick isn't late.
                Feedback.shared.start()
                store.reloadIfNeeded()
            case .background:
                Feedback.shared.stop()
            default:
                break
            }
        }
    }
}
