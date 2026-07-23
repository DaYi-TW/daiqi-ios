import SwiftData
import SwiftUI

struct EditPackingItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let item: PackingItem

    @State private var name: String
    @State private var category: String
    @State private var quantity: Int
    @State private var unit: String
    @State private var storageLocation: String
    @State private var isImportant: Bool
    @State private var requiresVerification: Bool
    @State private var errorMessage: String?

    init(item: PackingItem) {
        self.item = item
        _name = State(initialValue: item.name)
        _category = State(initialValue: item.category)
        _quantity = State(initialValue: item.quantity)
        _unit = State(initialValue: item.unit)
        _storageLocation = State(initialValue: item.storageLocation)
        _isImportant = State(initialValue: item.importance == .important)
        _requiresVerification = State(initialValue: item.requiresPeerVerification)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("物品") {
                    TextField("物品名稱", text: $name)
                    TextField("分類", text: $category)
                    Stepper("數量：\(quantity)", value: $quantity, in: 1...99)
                    TextField("單位", text: $unit)
                    TextField("放置位置", text: $storageLocation)
                }

                Section("重要性") {
                    Toggle("重要物品", isOn: $isImportant)
                    Toggle("需要同行者複核", isOn: $requiresVerification)
                        .disabled(!isImportant)
                }

                if item.status == .waitingForVerification && !requiresVerification {
                    Section {
                        Text("關閉複核後，這件已裝載物品會直接視為裝載完成。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("編輯物品")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("無法儲存物品", isPresented: Binding(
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
            try LocalActivityRepository(context: modelContext).updateItem(
                item,
                name: name,
                category: category,
                quantity: quantity,
                unit: unit,
                storageLocation: storageLocation,
                importance: isImportant ? .important : .normal,
                requiresPeerVerification: isImportant && requiresVerification,
                actorID: "local-user"
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
