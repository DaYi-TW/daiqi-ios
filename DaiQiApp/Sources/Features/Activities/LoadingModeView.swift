import SwiftData
import SwiftUI

struct LoadingModeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var items: [PackingItem]
    @State private var searchText = ""
    @State private var problemItem: PackingItem?
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
    }

    private var visibleItems: [PackingItem] {
        guard !searchText.isEmpty else { return items }
        return items.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.category.localizedCaseInsensitiveContains(searchText)
                || $0.storageLocation.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var pending: [PackingItem] {
        visibleItems.filter { !$0.isLoadingComplete && $0.status != .problem }
    }

    private var problems: [PackingItem] {
        visibleItems.filter { $0.status == .problem }
    }

    private var completed: [PackingItem] {
        visibleItems.filter(\.isLoadingComplete)
    }

    var body: some View {
        List {
            Section {
                let progress = ActivityProgress.calculate(items: items)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("已處理 \(progress.loaded) / \(progress.total)")
                            .font(.headline)
                        Spacer()
                        Text(progress.total == progress.loaded ? "裝載完成" : "連續確認即可")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: progress.loadedFraction)
                        .tint(Color.daiQiGreen)
                    Text("備妥與裝載是不同步驟；重要物品裝載後會進入同行者複核。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }

            if !pending.isEmpty {
                Section {
                    ForEach(pending) { item in
                        Button {
                            advance(item)
                        } label: {
                            HStack {
                                PackingItemSummaryRow(item: item)
                                Image(systemName: item.status == .prepared ? "shippingbox" : "checkmark")
                                    .foregroundStyle(Color.daiQiGreen)
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button("遇到問題", systemImage: "exclamationmark.triangle") {
                                problemItem = item
                            }
                            .tint(Color.daiQiRisk)
                        }
                    }
                } header: {
                    DaiQiSectionTitle("待處理", detail: "\(pending.count) 件")
                } footer: {
                    Text("待準備物品會先變成已備妥；再點一次才會標記已裝載。")
                }
            }

            if !problems.isEmpty {
                Section {
                    ForEach(problems) { item in
                        Button {
                            resolveProblem(item)
                        } label: {
                            PackingItemSummaryRow(item: item)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .leading) {
                            Button("更新原因", systemImage: "pencil") {
                                problemItem = item
                            }
                            .tint(Color.daiQiAmber)
                        }
                    }
                } header: {
                    DaiQiSectionTitle("需要處理", detail: "\(problems.count) 件")
                } footer: {
                    Text("點一下代表問題已解決且物品已備妥。")
                }
            }

            if !completed.isEmpty {
                Section {
                    ForEach(completed) { item in
                        PackingItemSummaryRow(item: item)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if item.status != .verified && item.status != .waivedAtDeparture {
                                    Button("撤回裝載", systemImage: "arrow.uturn.backward") {
                                        undoLoading(item)
                                    }
                                    .tint(.secondary)
                                }
                            }
                    }
                } header: {
                    DaiQiSectionTitle("已裝載", detail: "\(completed.count) 件")
                }
            }

            if visibleItems.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .navigationTitle("裝載模式")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "物品、分類或放置位置")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    DepartureCheckView(activity: activity)
                } label: {
                    Label("總檢查", systemImage: "checkmark.shield")
                }
            }
        }
        .sheet(item: $problemItem) { item in
            ProblemReportView(item: item) { message in
                reportProblem(item, message: message)
            }
        }
        .alert("無法更新裝載狀態", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func advance(_ item: PackingItem) {
        perform { repository in
            if item.status == .prepared {
                try repository.markLoaded(item, actorID: "local-user")
            } else {
                try repository.markPrepared(item, actorID: "local-user")
            }
        }
    }

    private func undoLoading(_ item: PackingItem) {
        perform { repository in
            try repository.markUnloaded(item, actorID: "local-user")
        }
    }

    private func resolveProblem(_ item: PackingItem) {
        perform { repository in
            try repository.resolveProblemAsPrepared(item, actorID: "local-user")
        }
    }

    private func reportProblem(_ item: PackingItem, message: String) {
        perform { repository in
            try repository.reportProblem(item, message: message, actorID: "local-user")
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

private struct ProblemReportView: View {
    @Environment(\.dismiss) private var dismiss
    let item: PackingItem
    let onSave: (String) -> Void
    @State private var selection = "找不到"
    @State private var detail = ""

    private let reasons = ["找不到", "等待購買", "來不及準備", "請求改派", "有替代品"]

    var body: some View {
        NavigationStack {
            Form {
                Section(item.name) {
                    Picker("問題", selection: $selection) {
                        ForEach(reasons, id: \.self) { Text($0) }
                    }
                    TextField("補充說明（選填）", text: $detail, axis: .vertical)
                }
                Section {
                    Text("回報後物品不會消失，而會移到「需要處理」。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("遇到問題")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("回報") {
                        let message = detail.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(message.isEmpty ? selection : "\(selection)：\(message)")
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
