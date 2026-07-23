import SwiftData
import SwiftUI

struct TemplateListView: View {
    @Query(sort: \PackingTemplate.updatedAt, order: .reverse)
    private var templates: [PackingTemplate]

    var body: some View {
        NavigationStack {
            List {
                Section("內建基礎範本") {
                    ForEach(BuiltInTemplateCatalog.all) { template in
                        NavigationLink {
                            BuiltInTemplateDetailView(template: template)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(template.name)
                                    .font(.system(.headline, design: .serif, weight: .bold))
                                Text(template.summary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section {
                    if templates.isEmpty {
                        Text("完成旅後回顧並逐項採納調整後，個人或同行範本會出現在這裡。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(templates) { template in
                            NavigationLink {
                                SavedTemplateDetailView(template: template)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(template.name)
                                        .font(.system(.headline, design: .serif, weight: .bold))
                                    Text(template.scopeRaw == TemplateScope.personal.rawValue ? "個人範本" : "同行範本")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                } header: {
                    Text("我的範本")
                }
            }
            .navigationTitle("範本")
        }
    }
}

private struct SavedTemplateDetailView: View {
    let template: PackingTemplate
    @Query private var items: [TemplateItem]

    init(template: PackingTemplate) {
        self.template = template
        let templateID = template.id
        _items = Query(
            filter: #Predicate<TemplateItem> { $0.templateID == templateID },
            sort: [SortDescriptor(\TemplateItem.sortIndex)]
        )
    }

    var body: some View {
        List {
            Section {
                LabeledContent("範圍", value: template.scope == .personal ? "個人" : "同行")
                LabeledContent("情境", value: template.kind.title)
                Text("從活動詳情的「＋」選單即可套用，套用前仍可逐項取消。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(Dictionary(grouping: items, by: \.category).keys.sorted(), id: \.self) { category in
                Section(category) {
                    ForEach(items.filter { $0.category == category }) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                Text("\(item.quantity) \(item.unit)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if item.importance == .important {
                                Text("重要")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.daiQiRisk)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct BuiltInTemplateDetailView: View {
    let template: BuiltInTemplateDefinition

    var body: some View {
        List {
            Section {
                Text(template.summary)
                    .foregroundStyle(.secondary)
                Text("請從活動詳情的「＋」選單套用；加入後每一項都能再編輯或刪除。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(Dictionary(grouping: template.items, by: \.category).keys.sorted(), id: \.self) { category in
                Section(category) {
                    ForEach(template.items.filter { $0.category == category }) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                Text("\(item.quantity) \(item.unit)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if item.importance == .important {
                                Text("重要")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Color.daiQiRisk)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
