import SwiftData

enum AppModelContainer {
    static let schema = Schema([
        TripActivity.self,
        PackingItem.self,
        ActivityMember.self,
        ManagedProfile.self,
        OperationEvent.self,
        PostTripReview.self,
        ReviewEntry.self,
        TemplateChange.self,
        PackingTemplate.self,
        TemplateItem.self,
        UserPreferences.self,
        CloudRecordCache.self,
        CloudSyncStateCache.self
    ])

    @MainActor
    static func make(inMemory: Bool = false) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    @MainActor
    static func makeOrCrash() -> ModelContainer {
        do {
            return try make()
        } catch {
            fatalError("無法建立 SwiftData ModelContainer：\(error.localizedDescription)")
        }
    }
}
