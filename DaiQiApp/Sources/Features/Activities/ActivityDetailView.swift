import SwiftData
import SwiftUI

struct ActivityDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var items: [PackingItem]
    @State private var isAddingItem = false
    @State private var showsTemplatePicker = false
    @State private var showsRecommendations = false
    @State private var showsReminderSettings = false
    @State private var editingItem: PackingItem?
    @State private var deletingItem: PackingItem?
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
    }

    private var progress: ActivityProgress {
        .calculate(items: items)
    }

    private var reminderFingerprint: String {
        let itemState = items.map { "\($0.id):\($0.statusRaw):\($0.updatedAt.timeIntervalSince1970)" }
            .joined(separator: "|")
        return "\(activity.departureAt.timeIntervalSince1970):\(activity.remindersEnabled):\(appState.hidesItemNamesOnLockScreen):\(itemState)"
    }

    var body: some View {
        List {
            Section {
                ActivityHeader(activity: activity)
                ActivityProgressView(progress: progress)
            }

            if !items.isEmpty && activity.status != .departed {
                Section("接下來") {
                    NavigationLink {
                        MemberAssignmentView(activity: activity)
                    } label: {
                        WorkflowLinkLabel(
                            icon: "person.2.fill",
                            title: "分工與複核",
                            detail: progress.waitingForVerification == 0
                                ? "管理成員與物品負責人"
                                : "\(progress.waitingForVerification) 件等待同行者複核",
                            color: progress.waitingForVerification == 0 ? .daiQiGreen : .daiQiAmber
                        )
                    }

                    NavigationLink {
                        LoadingModeView(activity: activity)
                    } label: {
                        WorkflowLinkLabel(
                            icon: "shippingbox.fill",
                            title: "裝載模式",
                            detail: progress.loaded == progress.total
                                ? "全部已處理"
                                : "還有 \(progress.total - progress.loaded) 件待裝載",
                            color: .daiQiGreen
                        )
                    }

                    NavigationLink {
                        DepartureCheckView(activity: activity)
                    } label: {
                        WorkflowLinkLabel(
                            icon: "checkmark.shield.fill",
                            title: "出發前總檢查",
                            detail: progress.unresolvedImportant == 0
                                ? "重要物品已有結果"
                                : "\(progress.unresolvedImportant) 件重要物品待處理",
                            color: progress.unresolvedImportant == 0 ? .daiQiGreen : .daiQiAmber
                        )
                    }
                }
            }

            Section {
                if items.isEmpty {
                    Text("尚未加入物品。先建立清單，再依序確認備妥、裝載與重要物品複核。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(items) { item in
                        PackingItemSummaryRow(item: item)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if [.accepted, .preparing, .prepared].contains(item.status) {
                                    togglePrepared(item)
                                }
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    deletingItem = item
                                } label: {
                                    Label("刪除", systemImage: "trash")
                                }
                                Button("編輯", systemImage: "pencil") {
                                    editingItem = item
                                }
                                .tint(Color.daiQiGreen)
                            }
                    }
                    .onMove(perform: moveItems)
                }
            } header: {
                DaiQiSectionTitle("清單", detail: "\(items.count) 件")
            }

            if activity.status == .departed || activity.status == .completed {
                Section("旅後") {
                    NavigationLink {
                        PostTripReviewView(activity: activity)
                    } label: {
                        WorkflowLinkLabel(
                            icon: "book.pages.fill",
                            title: "旅後回顧",
                            detail: activity.status == .completed ? "查看回顧與範本調整" : "記錄忘帶、未使用與數量問題",
                            color: .daiQiGreen
                        )
                    }
                }
            }
        }
        .navigationTitle(activity.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                EditButton()
                Button {
                    showsReminderSettings = true
                } label: {
                    Label("提醒設定", systemImage: activity.remindersEnabled ? "bell.fill" : "bell")
                }

                Menu {
                    Button("手動新增", systemImage: "square.and.pencil") {
                        isAddingItem = true
                    }
                    Button("套用基礎範本", systemImage: "square.stack") {
                        showsTemplatePicker = true
                    }
                    Button("取得智慧建議", systemImage: "sparkles") {
                        showsRecommendations = true
                    }
                } label: {
                    Label("加入內容", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddingItem) {
            AddPackingItemView(activity: activity)
        }
        .sheet(isPresented: $showsTemplatePicker) {
            TemplatePickerView(activity: activity)
        }
        .sheet(isPresented: $showsRecommendations) {
            RecommendationReviewView(activity: activity)
        }
        .sheet(isPresented: $showsReminderSettings) {
            ReminderSettingsView(activity: activity)
        }
        .sheet(item: $editingItem) { item in
            EditPackingItemView(item: item)
        }
        .confirmationDialog(
            "刪除「\(deletingItem?.name ?? "這件物品")」？",
            isPresented: Binding(
                get: { deletingItem != nil },
                set: { if !$0 { deletingItem = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("確認刪除", role: .destructive) {
                if let item = deletingItem {
                    deleteItem(item)
                }
                deletingItem = nil
            }
            Button("保留", role: .cancel) { deletingItem = nil }
        } message: {
            Text("操作會留下事件紀錄；相關未來提醒會重新計算。")
        }
        .task(id: reminderFingerprint) {
            guard activity.remindersEnabled else { return }
            await rebuildReminders(showError: false)
        }
        .alert("無法更新物品", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func togglePrepared(_ item: PackingItem) {
        let repository = LocalActivityRepository(context: modelContext)
        do {
            if item.status == .prepared {
                try repository.markPending(item, actorID: "local-user")
            } else {
                try repository.markPrepared(item, actorID: "local-user")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteItem(_ item: PackingItem) {
        do {
            try LocalActivityRepository(context: modelContext)
                .deleteItem(item, actorID: "local-user")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func moveItems(from source: IndexSet, to destination: Int) {
        var reordered = items
        reordered.move(fromOffsets: source, toOffset: destination)
        do {
            try LocalActivityRepository(context: modelContext).reorderItems(
                activityID: activity.id,
                orderedItems: reordered,
                actorID: "local-user"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func rebuildReminders(showError: Bool) async {
        do {
            let snapshot = NotificationScheduleSnapshot.make(
                activity: activity,
                items: items,
                hidesItemNames: appState.hidesItemNamesOnLockScreen
            )
            try await appState.services.notifications.rebuildSchedule(snapshot)
        } catch {
            if showError {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct ActivityHeader: View {
    let activity: TripActivity

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(
                activity.destination.isEmpty ? "尚未設定目的地" : activity.destination,
                systemImage: "mappin.and.ellipse"
            )
            Label {
                Text(activity.departureAt, format: .dateTime.year().month().day().hour().minute())
            } icon: {
                Image(systemName: "clock")
            }
            if !activity.transportation.isEmpty {
                Label(activity.transportation, systemImage: "car")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

private struct ActivityProgressView: View {
    let progress: ActivityProgress

    var body: some View {
        VStack(spacing: 12) {
            ProgressLine(
                label: "已備妥",
                value: progress.prepared,
                total: progress.total,
                fraction: progress.preparedFraction
            )
            ProgressLine(
                label: "已裝載／已有決定",
                value: progress.loaded,
                total: progress.total,
                fraction: progress.loadedFraction
            )

            if progress.problems > 0 || progress.unresolvedImportant > 0 {
                HStack {
                    if progress.problems > 0 {
                        Label("\(progress.problems) 件遇到問題", systemImage: "exclamationmark.triangle.fill")
                    }
                    Spacer()
                    if progress.unresolvedImportant > 0 {
                        Text("重要待處理 \(progress.unresolvedImportant)")
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.daiQiAmber)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ProgressLine: View {
    let label: String
    let value: Int
    let total: Int
    let fraction: Double

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(label)
                Spacer()
                Text("\(value) / \(total)")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            ProgressView(value: fraction)
                .tint(Color.daiQiGreen)
        }
    }
}

private struct WorkflowLinkLabel: View {
    let icon: String
    let title: String
    let detail: String
    let color: Color

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .foregroundStyle(Color.daiQiInk)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(color)
        }
    }
}

private struct AddPackingItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let activity: TripActivity

    @State private var name = ""
    @State private var category = "其他"
    @State private var quantity = 1
    @State private var unit = "件"
    @State private var storageLocation = ""
    @State private var isImportant = false
    @State private var requiresVerification = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("物品") {
                    TextField("物品名稱", text: $name)
                    TextField("分類", text: $category)
                    Stepper("數量：\(quantity)", value: $quantity, in: 1...99)
                    TextField("單位", text: $unit)
                    TextField("放置位置（例如後車廂）", text: $storageLocation)
                }
                Section("重要性") {
                    Toggle("重要物品", isOn: $isImportant)
                    Toggle("需要同行者複核", isOn: $requiresVerification)
                        .disabled(!isImportant)
                }
            }
            .navigationTitle("新增物品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("無法新增物品", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "未知錯誤")
            }
        }
    }

    private func save() {
        do {
            let repository = LocalActivityRepository(context: modelContext)
            let item = try repository.addItem(
                to: activity,
                name: name,
                category: category,
                quantity: quantity,
                unit: unit,
                importance: isImportant ? .important : .normal,
                requiresPeerVerification: isImportant && requiresVerification
            )
            item.storageLocation = storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
