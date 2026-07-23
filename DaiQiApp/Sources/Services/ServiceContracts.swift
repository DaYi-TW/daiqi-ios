import Foundation
@preconcurrency import CloudKit
import UIKit

struct SubscriptionSummary: Sendable, Equatable {
    let tier: SubscriptionTier
    let productIdentifier: String?
    let displayName: String
    let displayPrice: String?
    let expirationDate: Date?
}

protocol SubscriptionServicing: Sendable {
    func availableSubscriptions() async throws -> [SubscriptionSummary]
    func currentSubscription() async throws -> SubscriptionSummary
    func purchase(productIdentifier: String) async throws -> SubscriptionSummary
    func restorePurchases() async throws -> SubscriptionSummary
}

struct WeatherContextSummary: Sendable, Equatable {
    let destination: String
    let forecastDate: Date
    let summary: String
    let symbolName: String
    let precipitationChance: Double?
}

protocol WeatherContextProviding: Sendable {
    func context(for destination: String, departureAt: Date) async throws -> WeatherContextSummary?
}

struct UserPreferenceSnapshot: Sendable, Equatable {
    let displayName: String
    let appleUserIdentifier: String?
    let usesHistoryForRecommendations: Bool
    let hidesItemNamesOnLockScreen: Bool
    let subscriptionTier: SubscriptionTier
}

protocol UserPreferencePersisting: Sendable {
    func load() async throws -> UserPreferenceSnapshot?
    func save(_ snapshot: UserPreferenceSnapshot) async throws
}

protocol NotificationScheduling: Sendable {
    func authorizationStatus() async -> ReminderAuthorizationStatus
    func requestAuthorization() async throws -> Bool
    func rebuildSchedule(_ input: NotificationScheduleInput) async throws
    func cancelSchedule(activityID: UUID) async
}

enum ReminderAuthorizationStatus: String, Sendable, Equatable {
    case notDetermined
    case denied
    case authorized
    case provisional

    var allowsScheduling: Bool {
        self == .authorized || self == .provisional
    }
}

struct NotificationScheduleInput: Sendable, Equatable {
    let activityID: UUID
    let activityTitle: String
    let departureAt: Date
    let remindersEnabled: Bool
    let hidesItemNames: Bool
    let unpreparedCount: Int
    let unloadedCount: Int
    let unresolvedImportantCount: Int
    let unresolvedImportantNames: [String]
}

protocol DataExporting: Sendable {
    func export(selection: Set<DataExportCategory>) async throws -> URL
}

enum DataExportCategory: String, Codable, Hashable, Sendable {
    case account
    case activities
    case historyAndTemplates
}

protocol AccountDeleting: Sendable {
    func deleteHistoryAndLearning() async throws
    func deleteAccount(reauthenticationToken: Data) async throws
}

protocol ActivitySyncServicing: Sendable {
    func start() async
    func requestSync() async throws
}

@MainActor
protocol ActivitySharingServicing: Sendable {
    func makeSharingController(
        activityID: UUID,
        title: String
    ) async throws -> UICloudSharingController
}
