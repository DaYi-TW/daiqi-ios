import Foundation
import SwiftData

@Model
final class UserPreferences {
    var id: UUID
    var displayName: String
    var appleUserIdentifier: String?
    var usesHistoryForRecommendations: Bool
    var hidesItemNamesOnLockScreen: Bool
    var combinesReminderSummary: Bool
    var quietHoursEnabled: Bool
    var quietHoursStart: Int
    var quietHoursEnd: Int
    var subscriptionTierRaw: String
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        displayName: String = "",
        appleUserIdentifier: String? = nil,
        usesHistoryForRecommendations: Bool = true,
        hidesItemNamesOnLockScreen: Bool = false,
        combinesReminderSummary: Bool = true,
        quietHoursEnabled: Bool = true,
        quietHoursStart: Int = 22,
        quietHoursEnd: Int = 7,
        subscriptionTier: SubscriptionTier = .free,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.displayName = displayName
        self.appleUserIdentifier = appleUserIdentifier
        self.usesHistoryForRecommendations = usesHistoryForRecommendations
        self.hidesItemNamesOnLockScreen = hidesItemNamesOnLockScreen
        self.combinesReminderSummary = combinesReminderSummary
        self.quietHoursEnabled = quietHoursEnabled
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
        self.subscriptionTierRaw = subscriptionTier.rawValue
        self.updatedAt = updatedAt
    }
}

