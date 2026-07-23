import SwiftData
import SwiftUI

struct PostTripReviewView: View {
    @Environment(\.modelContext) private var modelContext
    let activity: TripActivity
    @Query private var items: [PackingItem]
    @Query private var reviews: [PostTripReview]
    @State private var selections: [UUID: ItemReviewSelection] = [:]
    @State private var manualEntries: [PostTripReviewEntryDraft] = []
    @State private var showsAddEntry = false
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _items = Query(
            filter: #Predicate<PackingItem> { $0.activityID == activityID },
            sort: [SortDescriptor(\PackingItem.sortIndex)]
        )
        _reviews = Query(filter: #Predicate<PostTripReview> { $0.activityID == activityID })
    }

    var body: some View {
        Group {
            if let review = reviews.first, review.savedAt != nil {
                SavedReviewSummaryView(activity: activity, review: review)
            } else {
                reviewForm
            }
        }
        .navigationTitle("旅後回顧")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsAddEntry) {
            AddReviewEntryView { manualEntries.append($0) }
        }
        .alert("無法儲存回顧", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private var reviewForm: some View {
        List {
            Section {
                Text("回顧只會提出下次調整建議，不會自動修改範本。沒有問題的物品可以維持「無需調整」。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("這次清單") {
                ForEach(items) { item in
                    Picker(selection: selectionBinding(for: item.id)) {
                        ForEach(ItemReviewSelection.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                            Text("\(item.quantity) \(item.unit)・\(item.category)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                ForEach(manualEntries) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.itemName)
                        Text(entry.kind.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .onDelete { manualEntries.remove(atOffsets: $0) }

                Button("補記清單外的物品", systemImage: "plus") {
                    showsAddEntry = true
                }
            } header: {
                Text("額外紀錄")
            }

            Section {
                Button("儲存回顧並檢查範本調整", action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.daiQiGreen)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func selectionBinding(for itemID: UUID) -> Binding<ItemReviewSelection> {
        Binding(
            get: { selections[itemID] ?? .none },
            set: { selections[itemID] = $0 }
        )
    }

    private func save() {
        let itemDrafts = items.compactMap { item -> PostTripReviewEntryDraft? in
            guard let selection = selections[item.id], selection != .none else { return nil }
            return selection.draft(for: item)
        }
        do {
            _ = try PostTripRepository(context: modelContext).saveReview(
                for: activity,
                entries: itemDrafts + manualEntries,
                actorID: "local-user"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private enum ItemReviewSelection: String, CaseIterable, Identifiable {
    case none
    case forgotten
    case purchased
    case unused
    case insufficient
    case right
    case tooMuch

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "無需調整"
        case .forgotten: "忘記攜帶"
        case .purchased: "途中臨時購買"
        case .unused: "完全未使用"
        case .insufficient: "數量不足"
        case .right: "數量剛好"
        case .tooMuch: "數量過多"
        }
    }

    func draft(for item: PackingItem) -> PostTripReviewEntryDraft? {
        switch self {
        case .none:
            nil
        case .forgotten:
            PostTripReviewEntryDraft(itemID: item.id, itemName: item.name, kind: .forgotten)
        case .purchased:
            PostTripReviewEntryDraft(itemID: item.id, itemName: item.name, kind: .purchasedDuringTrip)
        case .unused:
            PostTripReviewEntryDraft(itemID: item.id, itemName: item.name, kind: .unused)
        case .insufficient:
            PostTripReviewEntryDraft(
                itemID: item.id,
                itemName: item.name,
                kind: .quantityAssessment,
                quantityAssessment: .insufficient
            )
        case .right:
            PostTripReviewEntryDraft(
                itemID: item.id,
                itemName: item.name,
                kind: .quantityAssessment,
                quantityAssessment: .right
            )
        case .tooMuch:
            PostTripReviewEntryDraft(
                itemID: item.id,
                itemName: item.name,
                kind: .quantityAssessment,
                quantityAssessment: .tooMuch
            )
        }
    }
}

private struct AddReviewEntryView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (PostTripReviewEntryDraft) -> Void
    @State private var name = ""
    @State private var kind: ReviewEntryKind = .forgotten

    var body: some View {
        NavigationStack {
            Form {
                TextField("物品名稱", text: $name)
                Picker("紀錄類型", selection: $kind) {
                    Text(ReviewEntryKind.forgotten.title).tag(ReviewEntryKind.forgotten)
                    Text(ReviewEntryKind.purchasedDuringTrip.title).tag(ReviewEntryKind.purchasedDuringTrip)
                }
            }
            .navigationTitle("補記物品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("加入") {
                        onSave(PostTripReviewEntryDraft(itemName: name, kind: kind))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct SavedReviewSummaryView: View {
    let activity: TripActivity
    let review: PostTripReview
    @Query private var entries: [ReviewEntry]

    init(activity: TripActivity, review: PostTripReview) {
        self.activity = activity
        self.review = review
        let reviewID = review.id
        _entries = Query(filter: #Predicate<ReviewEntry> { $0.reviewID == reviewID })
    }

    var body: some View {
        List {
            Section {
                Label("回顧已儲存", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.daiQiGreen)
                if let savedAt = review.savedAt {
                    LabeledContent("完成時間") {
                        Text(savedAt, format: .dateTime.year().month().day().hour().minute())
                    }
                }
            }

            Section("紀錄") {
                if entries.isEmpty {
                    Text("這次沒有需要調整的項目。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.itemName)
                            Text(entry.quantityAssessment?.title ?? entry.kind.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                NavigationLink("逐項審核範本調整") {
                    TemplateChangeReviewView(activity: activity, review: review)
                }
            }
        }
    }
}
