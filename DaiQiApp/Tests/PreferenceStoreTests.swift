import Testing
@testable import DaiQi

struct PreferenceStoreTests {
    @Test
    @MainActor
    func preferencesRoundTripThroughSwiftData() async throws {
        let container = try AppModelContainer.make(inMemory: true)
        let store = SwiftDataPreferenceStore(container: container)
        let expected = UserPreferenceSnapshot(
            displayName: "露營領隊",
            appleUserIdentifier: "apple-user",
            usesHistoryForRecommendations: false,
            hidesItemNamesOnLockScreen: true,
            subscriptionTier: .full
        )

        try await store.save(expected)
        let restored = try await store.load()

        #expect(restored == expected)
    }
}
