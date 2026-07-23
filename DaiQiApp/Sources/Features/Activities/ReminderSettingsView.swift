import SwiftData
import SwiftUI
import UIKit

struct ReminderSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var items: [PackingItem]
    @State private var authorizationStatus: ReminderAuthorizationStatus = .notDetermined
    @State private var isWorking = false
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _items = Query(filter: #Predicate<PackingItem> { $0.activityID == activityID })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("系統通知權限", value: authorizationLabel)
                    LabeledContent("這個活動", value: activity.remindersEnabled ? "提醒已開啟" : "提醒已關閉")

                    if authorizationStatus == .denied,
                       let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                        Link("前往系統設定開啟通知", destination: settingsURL)
                    }
                } header: {
                    Text("狀態")
                } footer: {
                    Text("完成、改派或留下出發決定後，未來通知會依最新狀態取消並重排。")
                }

                Section("預設提醒節奏") {
                    ReminderRuleRow(time: "72 小時前", text: "尚未備妥的重要物品")
                    ReminderRuleRow(time: "24 小時前", text: "尚未備妥摘要")
                    ReminderRuleRow(time: "6 小時前", text: "開始裝載")
                    ReminderRuleRow(time: "2、1 小時前", text: "重要物品與領隊升級")
                    ReminderRuleRow(time: "30 分鐘前", text: "集中顯示未完成重要物品")
                    ReminderRuleRow(time: "出發時間", text: "進入出發前總檢查")
                }

                Section {
                    Button(activity.remindersEnabled ? "關閉這個活動的提醒" : "開啟通知並啟用提醒") {
                        Task { await toggleReminders() }
                    }
                    .disabled(isWorking)
                }
            }
            .navigationTitle("提醒計畫")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .task {
                authorizationStatus = await appState.services.notifications.authorizationStatus()
            }
            .alert("無法更新提醒", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "未知錯誤")
            }
        }
    }

    private var authorizationLabel: String {
        switch authorizationStatus {
        case .notDetermined: "尚未詢問"
        case .denied: "已拒絕"
        case .authorized: "已允許"
        case .provisional: "暫時允許"
        }
    }

    private func toggleReminders() async {
        isWorking = true
        defer { isWorking = false }
        do {
            if activity.remindersEnabled {
                activity.remindersEnabled = false
                try modelContext.save()
                await appState.services.notifications.cancelSchedule(activityID: activity.id)
            } else {
                let granted: Bool
                if authorizationStatus.allowsScheduling {
                    granted = true
                } else {
                    granted = try await appState.services.notifications.requestAuthorization()
                }
                authorizationStatus = await appState.services.notifications.authorizationStatus()
                guard granted && authorizationStatus.allowsScheduling else {
                    errorMessage = "通知權限未開啟；你仍可手動使用裝載模式與出發前總檢查。"
                    return
                }

                activity.remindersEnabled = true
                try modelContext.save()
                let snapshot = NotificationScheduleSnapshot.make(
                    activity: activity,
                    items: items,
                    hidesItemNames: appState.hidesItemNamesOnLockScreen
                )
                try await appState.services.notifications.rebuildSchedule(snapshot)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ReminderRuleRow: View {
    let time: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(time)
                .font(.subheadline.weight(.semibold))
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
