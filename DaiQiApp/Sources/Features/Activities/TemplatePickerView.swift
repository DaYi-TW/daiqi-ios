import SwiftData
import SwiftUI

struct TemplatePickerView: View {
    @Environment(\.dismiss) private var dismiss
    let activity: TripActivity
    @Query(sort: \PackingTemplate.updatedAt, order: .reverse)
    private var savedTemplates: [PackingTemplate]
    @Query private var savedTemplateItems: [TemplateItem]

    private var builtInTemplates: [BuiltInTemplateDefinition] {
        BuiltInTemplateCatalog.all.sorted {
            ($0.kind == activity.kind ? 0 : 1) < ($1.kind == activity.kind ? 0 : 1)
        }
    }

    private var savedDefinitions: [BuiltInTemplateDefinition] {
        savedTemplates.map { template in
            let items = savedTemplateItems
                .filter { $0.templateID == template.id }
                .sorted { $0.sortIndex < $1.sortIndex }
                .map {
                    PackingItemDraft(
                        id: $0.id,
                        name: $0.name,
                        category: $0.category,
                        quantity: $0.quantity,
                        unit: $0.unit,
                        importance: $0.importance,
                        requiresPeerVerification: $0.requiresPeerVerification,
                        reason: template.scope == .personal ? "個人旅後範本" : "同行旅後範本",
                        source: .template
                    )
                }
            return BuiltInTemplateDefinition(
                id: "saved.\(template.id.uuidString)",
                name: template.name,
                kind: template.kind,
                summary: "\(template.scope == .personal ? "個人" : "同行")範本・\(items.count) 項",
                items: items
            )
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("內建範本") {
                    ForEach(builtInTemplates) { template in
                        NavigationLink {
                            TemplateApplicationView(activity: activity, template: template)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(template.name)
                                        .font(.headline)
                                    if template.kind == activity.kind {
                                        Text("符合活動")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(Color.daiQiGreen)
                                    }
                                }
                                Text(template.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                if !savedDefinitions.isEmpty {
                    Section("我的旅後範本") {
                        ForEach(savedDefinitions) { template in
                            NavigationLink {
                                TemplateApplicationView(activity: activity, template: template)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(template.name)
                                        .font(.headline)
                                    Text(template.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .navigationTitle("選擇範本")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

private struct TemplateApplicationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let activity: TripActivity
    let template: BuiltInTemplateDefinition
    @Query private var existingItems: [PackingItem]
    @State private var selectedIDs: Set<UUID>
    @State private var resultMessage: String?
    @State private var errorMessage: String?

    init(activity: TripActivity, template: BuiltInTemplateDefinition) {
        self.activity = activity
        self.template = template
        let activityID = activity.id
        _existingItems = Query(filter: #Predicate<PackingItem> { $0.activityID == activityID })
        _selectedIDs = State(initialValue: Set(template.items.map(\.id)))
    }

    private var existingNames: Set<String> {
        Set(existingItems.map { normalized($0.name) })
    }

    private var selectedDrafts: [PackingItemDraft] {
        template.items.filter {
            selectedIDs.contains($0.id) && !existingNames.contains(normalized($0.name))
        }
    }

    var body: some View {
        List {
            Section {
                Text(template.summary)
                    .foregroundStyle(.secondary)
                Button(selectedIDs.count == template.items.count ? "取消全選" : "選取全部") {
                    selectedIDs = selectedIDs.count == template.items.count
                        ? []
                        : Set(template.items.map(\.id))
                }
            }

            ForEach(Dictionary(grouping: template.items, by: \.category).keys.sorted(), id: \.self) { category in
                Section(category) {
                    ForEach(template.items.filter { $0.category == category }) { draft in
                        let alreadyExists = existingNames.contains(normalized(draft.name))
                        Button {
                            guard !alreadyExists else { return }
                            if selectedIDs.contains(draft.id) {
                                selectedIDs.remove(draft.id)
                            } else {
                                selectedIDs.insert(draft.id)
                            }
                        } label: {
                            HStack {
                                Image(systemName: alreadyExists
                                      ? "checkmark.circle.fill"
                                      : selectedIDs.contains(draft.id) ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(alreadyExists ? Color.secondary : Color.daiQiGreen)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(draft.name)
                                        .foregroundStyle(Color.daiQiInk)
                                    Text(alreadyExists ? "清單已有" : "\(draft.quantity) \(draft.unit)・\(draft.reason)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if draft.importance == .important {
                                    Text("重要")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(Color.daiQiRisk)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(alreadyExists)
                    }
                }
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button("加入 \(selectedDrafts.count) 項") {
                apply()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.daiQiGreen)
            .controlSize(.large)
            .disabled(selectedDrafts.isEmpty)
            .frame(maxWidth: .infinity)
            .padding()
            .background(.bar)
        }
        .alert("範本已處理", isPresented: Binding(
            get: { resultMessage != nil },
            set: { if !$0 { resultMessage = nil } }
        )) {
            Button("完成") { dismiss() }
        } message: {
            Text(resultMessage ?? "")
        }
        .alert("無法套用範本", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func apply() {
        do {
            let result = try LocalActivityRepository(context: modelContext).applyTemplate(
                selectedDrafts,
                named: template.name,
                to: activity,
                actorID: "local-user"
            )
            resultMessage = "已加入 \(result.insertedCount) 項；略過 \(result.duplicateCount) 項重複物品。"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
}
