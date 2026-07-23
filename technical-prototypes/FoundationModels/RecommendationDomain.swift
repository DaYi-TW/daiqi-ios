import Foundation

enum TripKind: String, Codable, Sendable {
    case camping
    case travel
}

struct TripContext: Codable, Sendable {
    struct ManagedProfile: Codable, Sendable {
        enum Kind: String, Codable, Sendable {
            case child
            case pet
            case vehicle
        }

        let name: String
        let kind: Kind
    }

    let kind: TripKind
    let destination: String
    let durationDays: Int
    let adultCount: Int
    let transportation: String
    let weatherSummary: String?
    let activities: [String]
    let managedProfiles: [ManagedProfile]
    let previouslyForgottenItems: [String]
    let previouslyUnusedItems: [String]
}

enum SuggestionImportance: String, Codable, Sendable {
    case normal
    case important
}

enum RecommendationSource: String, Codable, Sendable {
    case appleFoundationModel
    case curatedFallback
}

struct PackingSuggestion: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    let name: String
    let category: String
    let quantity: Int
    let unit: String
    let reason: String
    let importance: SuggestionImportance
    let requiresPeerVerification: Bool
    let source: RecommendationSource

    init(
        id: UUID = UUID(),
        name: String,
        category: String,
        quantity: Int,
        unit: String,
        reason: String,
        importance: SuggestionImportance,
        requiresPeerVerification: Bool,
        source: RecommendationSource
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.quantity = quantity
        self.unit = unit
        self.reason = reason
        self.importance = importance
        self.requiresPeerVerification = requiresPeerVerification
        self.source = source
    }
}

enum RecommendationFallbackReason: String, Codable, Sendable {
    case modelUnavailable
    case unsupportedLocale
    case generationFailed
}

struct RecommendationResult: Codable, Sendable {
    let suggestions: [PackingSuggestion]
    let source: RecommendationSource
    let fallbackReason: RecommendationFallbackReason?
}

protocol PackingRecommendationProviding: Sendable {
    func recommendations(for context: TripContext) async -> RecommendationResult
}

