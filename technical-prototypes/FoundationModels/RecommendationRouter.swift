import Foundation

struct RecommendationRouter: PackingRecommendationProviding {
    private let fallback = RuleBasedRecommendationService()

    func recommendations(for context: TripContext) async -> RecommendationResult {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let appleService = AppleFoundationRecommendationService(fallback: fallback)
            return await appleService.recommendations(for: context)
        }
        #endif

        var result = await fallback.recommendations(for: context)
        result = RecommendationResult(
            suggestions: result.suggestions,
            source: .curatedFallback,
            fallbackReason: .modelUnavailable
        )
        return result
    }
}

