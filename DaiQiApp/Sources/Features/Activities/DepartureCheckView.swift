import SwiftData
import SwiftUI

struct DepartureCheckView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var items: [PackingItem]
    @State private var decisionItem: PackingItem?
    @State private var showsDelayDeparture = false
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
    }

    private var importantItems: [PackingItem] {
        items.filter { $0.importance == .important }
    }

    private var unresolved: [PackingItem] {
        importantItems.filter { !$0.isDepartureResolved }
    }

    private var resolved: [PackingItem] {
        importantItems.filter(\.isDepartureResolved)
    }

    var body: some View {
        Group {
            if activity.status == .departed {
                ContentUnavailableView {
                    Label("已完成出發檢查", systemImage: "checkmark.seal.fill")
                } description: {
                    Text("重要物品都已有結果，這個活動的提醒已停止。")
                }
            } else {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(unresolved.isEmpty
                                 ? "重要物品都確認完成，可以安心出發。"
                                 : "還有 \(unresolved.count) 件重要物品需要處理。")
                                .font(.headline)
                            Text("APP 不會替你阻止行程；每個未完成項目都必須完成複核，或留下領隊的明確決定。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Label(appState.syncMessage, systemImage: "icloud")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }

                    if !unresolved.isEmpty {
                        Section {
                            ForEach(unresolved) { item in
                                Button {
                                    decisionItem = item
                                } label: {
                                    HStack {
                                        PackingItemSummaryRow(item: item)
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            DaiQiSectionTitle("未完成重要物品", detail: "\(unresolved.count) 件")
                        }
                    }

                    if !resolved.isEmpty {
                        Section {
                            ForEach(resolved) { item in
                                PackingItemSummaryRow(item: item)
                            }
                        } header: {
                            DaiQiSectionTitle("已有結果", detail: "\(resolved.count) 件")
                        }
                    }

                    Section {
                        Button("延後出發時間", systemImage: "clock.arrow.circlepath") {
                            showsDelayDeparture = true
                        }

                        Button("確認出發並停止提醒", systemImage: "car.fill") {
                            confirmDeparture()
                        }
                        .disabled(!unresolved.isEmpty)
                        .foregroundStyle(unresolved.isEmpty ? Color.daiQiGreen : Color.gray)
                    } footer: {
                        if !unresolved.isEmpty {
                            Text("完成每一項的複核或領隊決定後，才能結束提醒。")
                        }
                    }
                }
            }
        }
        .navigationTitle("出發前總檢查")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $decisionItem) { item in
            DepartureDecisionView(
                item: item,
                onResolve: { resolution, note in
                    resolve(item, resolution: resolution, note: note)
                },
                onReassign: { reassign(item) }
            )
        }
        .sheet(isPresented: $showsDelayDeparture) {
            DelayDepartureView(currentDate: activity.departureAt) { newDate in
                delayDeparture(until: newDate)
            }
        }
        .alert("無法完成總檢查", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func resolve(
        _ item: PackingItem,
        resolution: DepartureResolution,
        note: String
    ) {
        perform { repository in
            try repository.resolveAtDeparture(
                item,
                resolution: resolution,
                note: note,
                actorID: "local-user"
            )
        }
    }

    private func reassign(_ item: PackingItem) {
        perform { repository in
            try repository.reassign(item, actorID: "local-user")
        }
    }

    private func delayDeparture(until date: Date) {
        perform { repository in
            try repository.delayDeparture(activity, until: date, actorID: "local-user")
        }
    }

    private func confirmDeparture() {
        do {
            try LocalActivityRepository(context: modelContext)
                .confirmDeparture(activity, actorID: "local-user")
            Task {
                await appState.services.notifications.cancelSchedule(activityID: activity.id)
            }
        } catch {
            errorMessage = error.localizedDescription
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

private struct DepartureDecisionView: View {
    @Environment(\.dismiss) private var dismiss
    let item: PackingItem
    let onResolve: (DepartureResolution, String) -> Void
    let onReassign: () -> Void
    @State private var resolution: DepartureResolution = .substituted
    @State private var note = ""

    private var requiresNote: Bool {
        resolution == .departAnyway
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PackingItemSummaryRow(item: item)
                    if !item.storageLocation.isEmpty {
                        LabeledContent("預定位置", value: item.storageLocation)
                    }
                    if !item.problemNote.isEmpty {
                        LabeledContent("目前問題", value: item.problemNote)
                    }
                }

                Section("領隊決定") {
                    Picker("處理方式", selection: $resolution) {
                        ForEach(DepartureResolution.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                    TextField(
                        requiresNote ? "請記錄仍要出發的原因" : "補充說明（選填）",
                        text: $note,
                        axis: .vertical
                    )
                }

                Section {
                    Button("重新分派", systemImage: "person.2.badge.gearshape") {
                        onReassign()
                        dismiss()
                    }
                } footer: {
                    Text("重新分派後，這件物品會回到待準備狀態，不會被視為已處理。")
                }
            }
            .navigationTitle("處理重要物品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("記錄決定") {
                        onResolve(resolution, note)
                        dismiss()
                    }
                    .disabled(requiresNote && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.large])
    }
}

private struct DelayDepartureView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Date) -> Void
    @State private var date: Date

    init(currentDate: Date, onSave: @escaping (Date) -> Void) {
        self.onSave = onSave
        _date = State(initialValue: max(currentDate, Date().addingTimeInterval(30 * 60)))
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("新的出發時間", selection: $date, in: Date()...)
                Text("儲存後會取消原排程，並依新的出發時間重新計算提醒。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("延後出發")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        onSave(date)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
