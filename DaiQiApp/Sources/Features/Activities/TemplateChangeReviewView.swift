import SwiftData
import SwiftUI

struct TemplateChangeReviewView: View {
    @Environment(\.modelContext) private var modelContext
    let activity: TripActivity
    let review: PostTripReview
    @Query private var changes: [TemplateChange]
    @State private var acceptedIDs = Set<UUID>()
    @State private var scope: TemplateScope = .personal
    @State private var resultMessage: String?
    @State private var errorMessage: String?

    init(activity: TripActivity, review: PostTripReview) {
        self.activity = activity
        self.review = review
        let reviewID = review.id
        _changes = Query(filter: #Predicate<TemplateChange> { $0.reviewID == reviewID })
    }

    var body: some View {
        List {
            Section {
                Text("每項調整都由你決定；未勾選的項目不會改變範本。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Picker("儲存範圍", selection: $scope) {
                    Text("個人範本").tag(TemplateScope.personal)
                    Text("同行範本").tag(TemplateScope.sharedGroup)
                }
                .pickerStyle(.segmented)
            }

            Section("待審調整") {
                if changes.isEmpty {
                    Text("這次沒有產生範本調整。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(changes) { change in
                        Button {
                            if acceptedIDs.contains(change.id) {
                                acceptedIDs.remove(change.id)
                            } else {
                                acceptedIDs.insert(change.id)
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: acceptedIDs.contains(change.id) ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(Color.daiQiGreen)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(change.itemName)
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color.daiQiInk)
                                    Text(change.changeType.title)
                                        .font(.caption)
                                        .foregroundStyle(Color.daiQiAmber)
                                    Text(change.reason)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    if let from = change.fromValue {
                                        Text("\(from) → \(change.toValue)")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section {
                Button("完成審核（採納 \(acceptedIDs.count) 項）", action: finalize)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.daiQiGreen)
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("範本調整")
        .navigationBarTitleDisplayMode(.inline)
        .alert("範本審核完成", isPresented: Binding(
            get: { resultMessage != nil },
            set: { if !$0 { resultMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(resultMessage ?? "")
        }
        .alert("無法更新範本", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知錯誤")
        }
    }

    private func finalize() {
        do {
            let decisions = changes.map {
                TemplateChangeDecision(
                    changeID: $0.id,
                    isAccepted: acceptedIDs.contains($0.id),
                    scope: scope
                )
            }
            let result = try PostTripRepository(context: modelContext).finalizeTemplateChanges(
                for: activity,
                reviewID: review.id,
                decisions: decisions,
                actorID: "local-user"
            )
            resultMessage = result.acceptedCount == 0
                ? "已完成審核，這次沒有套用任何範本調整。"
                : "已套用 \(result.acceptedCount) 項調整到\(scope == .personal ? "個人" : "同行")範本。"
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
