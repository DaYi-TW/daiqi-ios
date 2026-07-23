import Foundation

struct RuleBasedRecommendationService: PackingRecommendationProviding {
    func recommendations(for context: TripContext) async -> RecommendationResult {
        var suggestions: [PackingSuggestion] = []

        if context.kind == .camping {
            suggestions.append(contentsOf: [
                PackingSuggestion(
                    name: "帳篷本體",
                    category: "帳篷",
                    quantity: 1,
                    unit: "頂",
                    reason: "露營的基本住宿裝備。",
                    importance: .important,
                    requiresPeerVerification: true,
                    source: .curatedFallback
                ),
                PackingSuggestion(
                    name: "營柱與營釘",
                    category: "帳篷",
                    quantity: 1,
                    unit: "組",
                    reason: "帳篷無法只靠本體完成搭設。",
                    importance: .important,
                    requiresPeerVerification: true,
                    source: .curatedFallback
                )
            ])
        } else {
            suggestions.append(
                PackingSuggestion(
                    name: "必要證件",
                    category: "證件",
                    quantity: 1,
                    unit: "組",
                    reason: "依交通與目的地確認所需證件。",
                    importance: .important,
                    requiresPeerVerification: true,
                    source: .curatedFallback
                )
            )
        }

        if let weather = context.weatherSummary, weather.contains("雨") {
            suggestions.append(
                PackingSuggestion(
                    name: "防水布",
                    category: "雨具",
                    quantity: 1,
                    unit: "張",
                    reason: "天氣摘要包含降雨資訊。",
                    importance: .normal,
                    requiresPeerVerification: false,
                    source: .curatedFallback
                )
            )
        }

        if context.managedProfiles.contains(where: { $0.kind == .pet }) {
            suggestions.append(
                PackingSuggestion(
                    name: "寵物飼料",
                    category: "寵物",
                    quantity: max(context.durationDays, 1),
                    unit: "日份",
                    reason: "活動包含由大人代管的寵物。",
                    importance: .important,
                    requiresPeerVerification: true,
                    source: .curatedFallback
                )
            )
        }

        for item in context.previouslyForgottenItems where !suggestions.contains(where: { $0.name == item }) {
            suggestions.append(
                PackingSuggestion(
                    name: item,
                    category: "過去紀錄",
                    quantity: 1,
                    unit: "份",
                    reason: "過去活動曾回報忘記攜帶。",
                    importance: .normal,
                    requiresPeerVerification: false,
                    source: .curatedFallback
                )
            )
        }

        return RecommendationResult(
            suggestions: Array(suggestions.prefix(12)),
            source: .curatedFallback,
            fallbackReason: nil
        )
    }
}

