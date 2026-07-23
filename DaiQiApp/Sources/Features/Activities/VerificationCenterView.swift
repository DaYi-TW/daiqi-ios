import SwiftData
import SwiftUI

struct VerificationCenterView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var members: [ActivityMember]
    @Query private var items: [PackingItem]
    @State private var rejectionItem: PackingItem?
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _members = Query(filter: #Predicate<ActivityMember> { $0.activityID == activityID })
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
    }

    private var currentMember: ActivityMember? {
        members.first { $0.userID == "local-user" }
    }

    private var available: [PackingItem] {
        guard let currentMember else { return [] }
        return items.filter {
            guard $0.status == .waitingForVerification, let ownerID = $0.ownerMemberID else {
                return false
            }
            return ownerID != currentMember.id
        }
    }

    private var waitingForOthers: [PackingItem] {
        guard let currentMember else { return [] }
        return items.filter {
            $0.status == .waitingForVerification && $0.ownerMemberID == currentMember.id
        }
    }

    private var unassigned: [PackingItem] {
        items.filter { $0.status == .waitingForVerification && $0.ownerMemberID == nil }
    }

    var body: some View {
        List {
            Section {
                Text("複核者要實際確認數量與放置位置。主要負責人不能複核自己的物品。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if currentMember == nil {
                Section {
                    Text("找不到目前登入者在活動中的成員資料，請先完成同步。")
                        .foregroundStyle(Color.daiQiRisk)
                }
            } else if available.isEmpty && waitingForOthers.isEmpty && unassigned.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("目前沒有等待複核的物品", systemImage: "checkmark.shield")
                    } description: {
                        Text("重要物品裝載後，會自動出現在這裡。")
                    }
                }
            }

            if !available.isEmpty {
                Section {
                    ForEach(available) { item in
                        VStack(alignment: .leading, spacing: 10) {
                            PackingItemSummaryRow(item: item)
                            HStack {
                                Button("數量或位置不符") {
                                    rejectionItem = item
                                }
                                .buttonStyle(.bordered)
                                .tint(Color.daiQiRisk)

                                Spacer()

                                Button("確認複核") {
                                    verify(item)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(Color.daiQiGreen)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                } header: {
                    DaiQiSectionTitle("可由你複核", detail: "\(available.count) 件")
                }
            }

            if !waitingForOthers.isEmpty {
                Section {
                    ForEach(waitingForOthers) { item in
                        PackingItemSummaryRow(item: item)
                    }
                } header: {
                    DaiQiSectionTitle("等待其他成員", detail: "\(waitingForOthers.count) 件")
                } footer: {
                    Text("這些物品由你負責，因此不能由你自己複核。")
                }
            }

            if !unassigned.isEmpty {
                Section {
                    ForEach(unassigned) { item in
                        PackingItemSummaryRow(item: item)
                    }
                } header: {
                    DaiQiSectionTitle("缺少負責人", detail: "\(unassigned.count) 件")
                } footer: {
                    Text("返回分工中心指派負責人後，才能開始複核。")
                }
            }
        }
        .navigationTitle("複核中心")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $rejectionItem) { item in
            VerificationRejectionView(item: item) { note in
                reject(item, note: note)
            }
        }
        .alert("無法更新複核", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func verify(_ item: PackingItem) {
        guard let currentMember else { return }
        perform { repository in
            try repository.peerVerify(
                item,
                verifierMemberID: currentMember.id,
                actorID: "local-user"
            )
        }
    }

    private func reject(_ item: PackingItem, note: String) {
        guard let currentMember else { return }
        perform { repository in
            try repository.rejectVerification(
                item,
                verifierMemberID: currentMember.id,
                note: note,
                actorID: "local-user"
            )
        }
    }

    private func perform(_ operation: (LocalActivityRepository) throws -> Void) {
        do {
            try operation(LocalActivityRepository(context: modelContext))
            Task { await rebuildReminders() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func rebuildReminders() async {
        guard activity.remindersEnabled else { return }
        do {
            let snapshot = NotificationScheduleSnapshot.make(
                activity: activity,
                items: items,
                hidesItemNames: appState.hidesItemNamesOnLockScreen
            )
            try await appState.services.notifications.rebuildSchedule(snapshot)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

}

private struct VerificationRejectionView: View {
    @Environment(\.dismiss) private var dismiss
    let item: PackingItem
    let onSave: (String) -> Void
    @State private var reason = "數量不符"
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(item.name) {
                    Picker("問題", selection: $reason) {
                        Text("數量不符").tag("數量不符")
                        Text("放置位置不符").tag("放置位置不符")
                        Text("找不到物品").tag("找不到物品")
                        Text("物品損壞").tag("物品損壞")
                    }
                    TextField("補充說明（選填）", text: $note, axis: .vertical)
                }
            }
            .navigationTitle("複核未通過")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("回報") {
                        let detail = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(detail.isEmpty ? reason : "\(reason)：\(detail)")
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
