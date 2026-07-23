import Foundation
import SwiftData

struct ServiceContainer: Sendable {
    let recommendations: any PackingRecommendationProviding
    let subscriptions: any SubscriptionServicing
    let notifications: any NotificationScheduling
    let weather: any WeatherContextProviding
    let preferences: any UserPreferencePersisting
    let dataExporter: any DataExporting
    let accountDeletion: any AccountDeleting
    let sync: any ActivitySyncServicing
    let sharing: any ActivitySharingServicing

    @MainActor
    static let live: ServiceContainer = {
        live(modelContainer: AppModelContainer.makeOrCrash())
    }()

    @MainActor
    static func live(modelContainer: ModelContainer) -> ServiceContainer {
        let cloudContainerIdentifier = Bundle.main.object(
            forInfoDictionaryKey: "DaiQiCloudContainerIdentifier"
        ) as? String ?? "iCloud.com.example.DaiQi"
        let localData = LocalDataService(
            modelContainer: modelContainer,
            cloudContainerIdentifier: cloudContainerIdentifier
        )
        return ServiceContainer(
            recommendations: RecommendationRouter(),
            subscriptions: StoreKitSubscriptionService(),
            notifications: UserNotificationService(),
            weather: WeatherKitContextService(),
            preferences: SwiftDataPreferenceStore(container: modelContainer),
            dataExporter: localData,
            accountDeletion: localData,
            sync: CloudKitActivitySyncService(
                modelContainer: modelContainer,
                containerIdentifier: cloudContainerIdentifier
            ),
            sharing: CloudKitActivitySharingService(
                modelContainer: modelContainer,
                containerIdentifier: cloudContainerIdentifier
            )
        )
    }
}
