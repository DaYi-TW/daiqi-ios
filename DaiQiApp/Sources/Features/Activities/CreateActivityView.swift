import SwiftData
import SwiftUI

struct CreateActivityView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var title = ""
    @State private var kind: TripActivityKind = .camping
    @State private var destination = ""
    @State private var departureAt = Date().addingTimeInterval(7 * 24 * 60 * 60)
    @State private var transportation = ""
    @State private var errorMessage: String?

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("活動類型") {
                    Picker("情境", selection: $kind) {
                        ForEach(TripActivityKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("基本資料") {
                    TextField("活動名稱", text: $title)
                    TextField("目的地", text: $destination)
                    DatePicker("出發時間", selection: $departureAt)
                    TextField("交通方式", text: $transportation)
                }

                Section {
                    Text("建立後仍可修改所有資料；智慧推薦只會進入待審區。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("建立活動")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("建立", action: save)
                        .disabled(!canSave)
                }
            }
            .alert("無法建立活動", isPresented: Binding(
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
            _ = try repository.createActivity(
                title: title,
                kind: kind,
                destination: destination,
                departureAt: departureAt,
                transportation: transportation
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

