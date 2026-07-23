import SwiftData
import SwiftUI

private enum ActivityNavigationRoute: Hashable {
    case detail(UUID)
    case departureCheck(UUID)
}

struct ActivityListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    @Query(sort: \TripActivity.departureAt) private var activities: [TripActivity]
    @State private var isCreating = false
    @State private var deletionError: String?
    @State private var path: [ActivityNavigationRoute] = []

    private var currentActivities: [TripActivity] {
        activities.filter { ![.completed, .archived].contains($0.status) }
    }

    private var historyActivities: [TripActivity] {
        activities.filter { [.completed, .archived].contains($0.status) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if activities.isEmpty {
                    ContentUnavailableView {
                        Label("還沒有活動", systemImage: "backpack")
                    } description: {
                        Text("先建立一次露營或旅遊，再決定要從空白、範本或智慧建議開始。")
                    } actions: {
                        Button("建立第一個活動") { isCreating = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        if !currentActivities.isEmpty {
                            Section("進行中") {
                                ForEach(currentActivities) { activity in
                                    NavigationLink(value: ActivityNavigationRoute.detail(activity.id)) {
                                        ActivityRow(activity: activity)
                                    }
                                }
                                .onDelete { delete(at: $0, in: currentActivities) }
                            }
                        }

                        if !historyActivities.isEmpty {
                            Section("歷史活動") {
                                ForEach(historyActivities) { activity in
                                    NavigationLink(value: ActivityNavigationRoute.detail(activity.id)) {
                                        ActivityRow(activity: activity)
                                    }
                                }
                                .onDelete { delete(at: $0, in: historyActivities) }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.daiQiPaper)
                }
            }
            .navigationTitle("你的活動")
            .navigationDestination(for: ActivityNavigationRoute.self) { route in
                switch route {
                case .detail(let activityID):
                    if let activity = activities.first(where: { $0.id == activityID }) {
                        ActivityDetailView(activity: activity)
                    } else {
                        MissingActivityView()
                    }
                case .departureCheck(let activityID):
                    if let activity = activities.first(where: { $0.id == activityID }) {
                        DepartureCheckView(activity: activity)
                    } else {
                        MissingActivityView()
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("建立", systemImage: "plus") { isCreating = true }
                }
            }
            .sheet(isPresented: $isCreating) {
                CreateActivityView()
            }
            .alert("無法刪除活動", isPresented: Binding(
                get: { deletionError != nil },
                set: { if !$0 { deletionError = nil } }
            )) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(deletionError ?? "未知錯誤")
            }
            .onChange(of: appState.pendingRoute) { _, route in
                guard let route else { return }
                path = navigationPath(for: route)
                appState.pendingRoute = nil
            }
            .task {
                if let route = appState.pendingRoute {
                    path = navigationPath(for: route)
                    appState.pendingRoute = nil
                }
            }
        }
    }

    private func navigationPath(for route: AppState.Route) -> [ActivityNavigationRoute] {
        switch route.destination {
        case .activity:
            [.detail(route.activityID)]
        case .departureCheck:
            [.detail(route.activityID), .departureCheck(route.activityID)]
        }
    }

    private func delete(at offsets: IndexSet, in source: [TripActivity]) {
        let repository = LocalActivityRepository(context: modelContext)
        let activitiesToDelete = offsets.map { source[$0] }
        for activity in activitiesToDelete {
            do {
                let activityID = activity.id
                try repository.deleteActivity(activity)
                Task {
                    await appState.services.notifications.cancelSchedule(activityID: activityID)
                }
            } catch {
                deletionError = error.localizedDescription
                return
            }
        }
    }
}

private struct MissingActivityView: View {
    var body: some View {
        ContentUnavailableView(
            "找不到活動",
            systemImage: "exclamationmark.triangle",
            description: Text("活動可能已在其他裝置刪除。")
        )
    }
}

private struct ActivityRow: View {
    let activity: TripActivity

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(activity.title)
                .font(.system(.headline, design: .serif, weight: .bold))
                .foregroundStyle(Color.daiQiInk)

            Text(activity.destination.isEmpty ? "尚未設定目的地" : activity.destination)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack {
                Text(activity.departureAt, format: .dateTime.month().day().hour().minute())
                Spacer()
                Text(activity.kind.title)
                    .foregroundStyle(Color.daiQiGreen)
            }
            .font(.caption)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}
