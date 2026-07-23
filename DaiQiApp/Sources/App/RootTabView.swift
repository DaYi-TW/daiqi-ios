import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var appState
    enum Tab: Hashable {
        case activities
        case templates
        case settings
    }

    @State private var selection: Tab = .activities

    var body: some View {
        TabView(selection: $selection) {
            ActivityListView()
                .tabItem { Label("活動", systemImage: "list.bullet.clipboard") }
                .tag(Tab.activities)

            TemplateListView()
                .tabItem { Label("範本", systemImage: "square.stack") }
                .tag(Tab.templates)

            SettingsRootView()
                .tabItem { Label("設定", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .onChange(of: appState.pendingRoute) { _, route in
            if route != nil { selection = .activities }
        }
    }
}
