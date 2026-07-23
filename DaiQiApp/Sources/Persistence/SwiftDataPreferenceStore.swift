import SwiftData

actor SwiftDataPreferenceStore: UserPreferencePersisting {
    private let context: ModelContext

    init(container: ModelContainer) {
        context = ModelContext(container)
        context.autosaveEnabled = false
    }

    func load() throws -> UserPreferenceSnapshot? {
        guard let preferences = try context.fetch(FetchDescriptor<UserPreferences>()).first else {
            return nil
        }
        return UserPreferenceSnapshot(
            displayName: preferences.displayName,
            appleUserIdentifier: preferences.appleUserIdentifier,
            usesHistoryForRecommendations: preferences.usesHistoryForRecommendations,
            hidesItemNamesOnLockScreen: preferences.hidesItemNamesOnLockScreen,
            subscriptionTier: SubscriptionTier(rawValue: preferences.subscriptionTierRaw) ?? .free
        )
    }

    func save(_ snapshot: UserPreferenceSnapshot) throws {
        let preferences: UserPreferences
        if let existing = try context.fetch(FetchDescriptor<UserPreferences>()).first {
            preferences = existing
        } else {
            preferences = UserPreferences()
            context.insert(preferences)
        }
        preferences.displayName = snapshot.displayName
        preferences.appleUserIdentifier = snapshot.appleUserIdentifier
        preferences.usesHistoryForRecommendations = snapshot.usesHistoryForRecommendations
        preferences.hidesItemNamesOnLockScreen = snapshot.hidesItemNamesOnLockScreen
        preferences.subscriptionTierRaw = snapshot.subscriptionTier.rawValue
        preferences.updatedAt = Date()
        try context.save()
    }
}
