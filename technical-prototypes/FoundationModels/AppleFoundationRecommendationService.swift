import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
actor AppleFoundationRecommendationService: PackingRecommendationProviding {
    private let model = SystemLanguageModel.default
    private let fallback: RuleBasedRecommendationService
    private let locale = Locale(identifier: "zh-Hant-TW")

    init(fallback: RuleBasedRecommendationService = RuleBasedRecommendationService()) {
        self.fallback = fallback
    }

    func recommendations(for context: TripContext) async -> RecommendationResult {
        guard case .available = model.availability else {
            return await fallbackResult(for: context, reason: .modelUnavailable)
        }

        guard model.supportsLocale(locale) else {
            return await fallbackResult(for: context, reason: .unsupportedLocale)
        }

        let session = LanguageModelSession(
            model: model,
            tools: [PackingKnowledgeTool()],
            instructions: """
            The person's locale is zh-Hant-TW.
            You MUST respond in Traditional Chinese used in Taiwan.
            Produce only relevant packing suggestions for the provided trip.
            Use the lookupPackingKnowledge tool when curated knowledge can ground a suggestion.
            Keep reasons factual and short. Never promise that the list guarantees safety.
            Do not mark any item as completed. The person reviews every suggestion before adding it.
            """
        )

        do {
            let response = try await session.respond(
                to: prompt(for: context),
                generating: GeneratedPackingPlan.self
            )

            let normalized = normalize(response.content.items)
            guard !normalized.isEmpty else {
                return await fallbackResult(for: context, reason: .generationFailed)
            }

            return RecommendationResult(
                suggestions: normalized,
                source: .appleFoundationModel,
                fallbackReason: nil
            )
        } catch LanguageModelError.unsupportedLanguageOrLocale(_) {
            return await fallbackResult(for: context, reason: .unsupportedLocale)
        } catch {
            return await fallbackResult(for: context, reason: .generationFailed)
        }
    }

    private func fallbackResult(
        for context: TripContext,
        reason: RecommendationFallbackReason
    ) async -> RecommendationResult {
        let result = await fallback.recommendations(for: context)
        return RecommendationResult(
            suggestions: result.suggestions,
            source: .curatedFallback,
            fallbackReason: reason
        )
    }

    private func normalize(_ generated: [GeneratedPackingItem]) -> [PackingSuggestion] {
        var seenNames = Set<String>()

        return generated.compactMap { item in
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }

            let key = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
            guard seenNames.insert(key).inserted else { return nil }

            let isSafetyCritical = ["護照", "處方藥", "急救箱", "帳篷本體", "營柱與營釘"].contains(name)
            let importance: SuggestionImportance = isSafetyCritical || item.importance == .important
                ? .important
                : .normal

            return PackingSuggestion(
                name: name,
                category: item.category.trimmingCharacters(in: .whitespacesAndNewlines),
                quantity: min(max(item.quantity, 1), 50),
                unit: item.unit.trimmingCharacters(in: .whitespacesAndNewlines),
                reason: item.reason.trimmingCharacters(in: .whitespacesAndNewlines),
                importance: importance,
                requiresPeerVerification: isSafetyCritical || item.requiresPeerVerification,
                source: .appleFoundationModel
            )
        }
        .prefix(12)
        .map { $0 }
    }

    private func prompt(for context: TripContext) -> String {
        let profiles = context.managedProfiles
            .map { "\($0.name)(\($0.kind.rawValue))" }
            .joined(separator: "、")

        return """
        請為以下活動提出待審攜帶建議：
        類型：\(context.kind.rawValue)
        目的地：\(context.destination)
        天數：\(context.durationDays)
        成人：\(context.adultCount)
        交通：\(context.transportation)
        天氣摘要：\(context.weatherSummary ?? "未知")
        活動：\(context.activities.joined(separator: "、"))
        代管對象：\(profiles.isEmpty ? "無" : profiles)
        過去曾忘帶：\(context.previouslyForgottenItems.joined(separator: "、"))
        過去未使用：\(context.previouslyUnusedItems.joined(separator: "、"))

        最多提出 12 項。不要重複輸入內容，不要把建議描述成安全保證。
        """
    }
}
#endif

