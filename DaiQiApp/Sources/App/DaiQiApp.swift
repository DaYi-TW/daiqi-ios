import SwiftData
import SwiftUI

@main
struct DaiQiApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let modelContainer: ModelContainer
    @State private var appState: AppState

    init() {
        let container = AppModelContainer.makeOrCrash()
        modelContainer = container
        _appState = State(initialValue: AppState(
            services: .live(modelContainer: container)
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .tint(.daiQiGreen)
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                Task { await appState.syncNow() }
            }
        }
    }
}
