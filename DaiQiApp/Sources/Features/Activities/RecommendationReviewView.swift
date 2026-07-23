import SwiftData
import SwiftUI

struct RecommendationReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    let activity: TripActivity
    @Query private var existingItems: [PackingItem]
    @Query private var members: [ActivityMember]
    @Query private var profiles: [ManagedProfile]
    @Query private var reviewEntries: [ReviewEntry]
    @State private var recommendationResult: RecommendationResult?
    @State private var weatherContext: WeatherContextSummary?
    @State private var selectedIDs = Set<UUID>()
    @State private var isLoading = true
    @State private var resultMessage: String?
    @State private var errorMessage: String?

    init(activity: TripActivity) {
        self.activity = activity
        let activityID = activity.id
        _existingItems = Query(filter: #Predicate<PackingItem> { $0.activityID == activityID })
        _members = Query(filter: #Predicate<ActivityMember> { $0.activityID == activityID })
        _profiles = Query(filter: #Predicate<ManagedProfile> { $0.activityID == activityID })
    }

    private var suggestions: [PackingSuggestion] {
        recommendationResult?.suggestions ?? []
    }

    private var existingNames: Set<String> {
        Set(existingItems.map { normalized($0.name) })
    }

    private var selectableSuggestions: [PackingSuggestion] {
        suggestions.filter { !existingNames.contains(normalized($0.name)) }
    }

    private var selectedSuggestions: [PackingSuggestion] {
        selectableSuggestions.filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    VStack(spacing: 14) {
                        ProgressView()
                        Text("正在整理與活動相關的待審建議…")
                            .foregroundStyle(.secondary)
                    }
                } else if suggestions.isEmpty {
                    ContentUnavailableView {
                        Label("目前沒有建議", systemImage: "sparkles")
                    } description: {
                        Text("可以稍後重試，或先使用露營／旅遊基礎範本。")
                    } actions: {
                        Button("重新產生") { Task { await load() } }
                    }
                } else {
                    List {
                        Section {
                            HStack {
                                Label(sourceLabel, systemImage: sourceIcon)
                                    .foregroundStyle(Color.daiQiGreen)
                                Spacer()
                                Button(selectedIDs.count == selectableSuggestions.count ? "取消全選" : "選取可加入項目") {
                                    selectedIDs = selectedIDs.count == selectableSuggestions.count
                                        ? []
                                        : Set(selectableSuggestions.map(\.id))
                                }
                                .font(.caption)
                            }

                            if let fallbackText {
                                Text(fallbackText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if let weatherContext {
                                Label(weatherContext.summary, systemImage: weatherContext.symbolName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .accessibilityLabel("出發日天氣：\(weatherContext.summary)")
                            }

                            Text("建議不會自動加入清單，也不會被標記為完成；請逐項確認。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ForEach(suggestions) { suggestion in
                            let alreadyExists = existingNames.contains(normalized(suggestion.name))
                            Button {
                                guard !alreadyExists else { return }
                                if selectedIDs.contains(suggestion.id) {
                                    selectedIDs.remove(suggestion.id)
                                } else {
                                    selectedIDs.insert(suggestion.id)
                                }
                            } label: {
                                HStack(alignment: .top, spacing: 11) {
                                    Image(systemName: alreadyExists
                                          ? "checkmark.circle.fill"
                                          : selectedIDs.contains(suggestion.id) ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(alreadyExists ? Color.secondary : Color.daiQiGreen)
                                        .padding(.top, 2)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(suggestion.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(Color.daiQiInk)
                                            if suggestion.importance == .important {
                                                Text("重要")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle(Color.daiQiRisk)
                                            }
                                        }
                                        Text(alreadyExists ? "清單已有" : "\(suggestion.quantity) \(suggestion.unit)・\(suggestion.category)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text(suggestion.reason)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(alreadyExists)
                        }
                    }
                }
            }
            .navigationTitle("待審智慧建議")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("重新產生", systemImage: "arrow.clockwise") {
                        Task { await load() }
                    }
                    .disabled(isLoading)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !isLoading && !suggestions.isEmpty {
                    Button("採納 \(selectedSuggestions.count) 項") {
                        accept()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.daiQiGreen)
                    .controlSize(.large)
                    .disabled(selectedSuggestions.isEmpty)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.bar)
                }
            }
            .task { await load() }
            .alert("建議已處理", isPresented: Binding(
                get: { resultMessage != nil },
                set: { if !$0 { resultMessage = nil } }
            )) {
                Button("完成") { dismiss() }
            } message: {
                Text(resultMessage ?? "")
            }
            .alert("無法加入建議", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "未知錯誤")
            }
        }
    }

    private var sourceLabel: String {
        recommendationResult?.source == .appleFoundationModel
            ? "Apple Foundation Models"
            : "標準規則建議"
    }

    private var sourceIcon: String {
        recommendationResult?.source == .appleFoundationModel ? "apple.intelligence" : "checklist"
    }

    private var fallbackText: String? {
        guard let reason = recommendationResult?.fallbackReason else { return nil }
        switch reason {
        case .modelUnavailable:
            "這台裝置目前無法使用 Apple Intelligence，已改用標準建議。"
        case .unsupportedLocale:
            "目前語言或地區不支援，已改用標準建議。"
        case .generationFailed:
            "智慧建議產生失敗，已自動改用標準建議。"
        }
    }

    private func load() async {
        isLoading = true
        selectedIDs = []
        weatherContext = try? await appState.services.weather.context(
            for: activity.destination,
            departureAt: activity.departureAt
        )
        recommendationResult = await appState.services.recommendations.recommendations(
            for: tripContext(weatherSummary: weatherContext?.summary)
        )
        isLoading = false
    }

    private func accept() {
        do {
            let drafts = selectedSuggestions.map { PackingItemDraft(suggestion: $0) }
            let result = try LocalActivityRepository(context: modelContext).acceptSuggestions(
                drafts,
                to: activity,
                actorID: "local-user"
            )
            resultMessage = "已加入 \(result.insertedCount) 項；略過 \(result.duplicateCount) 項重複物品。"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func tripContext(weatherSummary: String?) -> TripContext {
        let durationDays: Int
        if let returnAt = activity.returnAt {
            let days = Calendar.current.dateComponents(
                [.day],
                from: Calendar.current.startOfDay(for: activity.departureAt),
                to: Calendar.current.startOfDay(for: returnAt)
            ).day ?? 0
            durationDays = max(days + 1, 1)
        } else {
            durationDays = 1
        }

        let contextProfiles = profiles.compactMap { profile -> TripContext.ManagedProfile? in
            guard let profileKind = ManagedProfileKind(rawValue: profile.kindRaw) else {
                return nil
            }
            let kind: TripContext.ManagedProfile.Kind
            switch profileKind {
            case .child: kind = .child
            case .pet: kind = .pet
            case .vehicle: kind = .vehicle
            case .familyMember, .custom: return nil
            }
            return TripContext.ManagedProfile(name: profile.name, kind: kind)
        }

        return TripContext(
            kind: activity.kind == .camping ? .camping : .travel,
            destination: activity.destination,
            durationDays: durationDays,
            adultCount: max(members.filter { $0.invitationStatusRaw == InvitationStatus.accepted.rawValue }.count, 1),
            transportation: activity.transportation,
            weatherSummary: weatherSummary,
            activities: [activity.kind == .camping ? "住宿露營" : "一般旅遊"],
            managedProfiles: contextProfiles,
            previouslyForgottenItems: reviewEntries
                .filter { $0.kindRaw == ReviewEntryKind.forgotten.rawValue }
                .map(\.itemName),
            previouslyUnusedItems: reviewEntries
                .filter { $0.kindRaw == ReviewEntryKind.unused.rawValue }
                .map(\.itemName)
        )
    }

    private func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }
}
