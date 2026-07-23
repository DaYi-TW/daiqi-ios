@preconcurrency import UserNotifications
@preconcurrency import CloudKit
import Foundation
import SwiftData

actor LocalDataService: DataExporting, AccountDeleting {
    private let modelContainer: ModelContainer
    private let cloudContainerIdentifier: String

    init(
        modelContainer: ModelContainer,
        cloudContainerIdentifier: String? = nil
    ) {
        self.modelContainer = modelContainer
        self.cloudContainerIdentifier = cloudContainerIdentifier
            ?? (Bundle.main.object(forInfoDictionaryKey: "DaiQiCloudContainerIdentifier") as? String)
            ?? "iCloud.com.example.DaiQi"
    }

    func export(selection: Set<DataExportCategory>) async throws -> URL {
        let modelContainer = self.modelContainer
        try await MainActor.run {
            let context = modelContainer.mainContext
            var document: [String: Any] = [
                "schemaVersion": 1,
                "generatedAt": ISO8601DateFormatter().string(from: Date()),
                "categories": selection.map(\.rawValue).sorted()
            ]

            if selection.contains(.account) {
                let preferences = try context.fetch(FetchDescriptor<UserPreferences>())
                document["account"] = preferences.map {
                    [
                        "displayName": $0.displayName,
                        "usesHistoryForRecommendations": $0.usesHistoryForRecommendations,
                        "hidesItemNamesOnLockScreen": $0.hidesItemNamesOnLockScreen,
                        "combinesReminderSummary": $0.combinesReminderSummary,
                        "quietHoursEnabled": $0.quietHoursEnabled,
                        "quietHoursStart": $0.quietHoursStart,
                        "quietHoursEnd": $0.quietHoursEnd,
                        "subscriptionTier": $0.subscriptionTierRaw,
                        "updatedAt": Self.iso($0.updatedAt)
                    ] as [String: Any]
                }
            }

            if selection.contains(.activities) {
                let activities = try context.fetch(FetchDescriptor<TripActivity>())
                let items = try context.fetch(FetchDescriptor<PackingItem>())
                let members = try context.fetch(FetchDescriptor<ActivityMember>())
                let profiles = try context.fetch(FetchDescriptor<ManagedProfile>())
                let events = try context.fetch(FetchDescriptor<OperationEvent>())
                document["activities"] = activities.map { activity in
                    [
                        "id": activity.id.uuidString,
                        "title": activity.title,
                        "kind": activity.kindRaw,
                        "destination": activity.destination,
                        "departureAt": Self.iso(activity.departureAt),
                        "returnAt": Self.jsonOptional(activity.returnAt.map { Self.iso($0) }),
                        "transportation": activity.transportation,
                        "status": activity.statusRaw,
                        "items": items.filter { $0.activityID == activity.id }.map { Self.itemDictionary($0) },
                        "members": members.filter { $0.activityID == activity.id }.map { Self.memberDictionary($0) },
                        "managedProfiles": profiles.filter { $0.activityID == activity.id }.map { Self.profileDictionary($0) },
                        "operationEvents": events.filter { $0.activityID == activity.id }.map { Self.eventDictionary($0) }
                    ] as [String: Any]
                }
            }

            if selection.contains(.historyAndTemplates) {
                let reviews = try context.fetch(FetchDescriptor<PostTripReview>())
                let entries = try context.fetch(FetchDescriptor<ReviewEntry>())
                let changes = try context.fetch(FetchDescriptor<TemplateChange>())
                let templates = try context.fetch(FetchDescriptor<PackingTemplate>())
                let templateItems = try context.fetch(FetchDescriptor<TemplateItem>())
                document["reviews"] = reviews.map { review in
                    [
                        "id": review.id.uuidString,
                        "activityID": review.activityID.uuidString,
                        "savedAt": Self.jsonOptional(review.savedAt.map { Self.iso($0) }),
                        "entries": entries.filter { $0.reviewID == review.id }.map {
                            [
                                "itemName": $0.itemName,
                                "kind": $0.kindRaw,
                                "quantityAssessment": Self.jsonOptional($0.quantityAssessmentRaw),
                                "note": $0.note
                            ] as [String: Any]
                        },
                        "templateChanges": changes.filter { $0.reviewID == review.id }.map {
                            [
                                "itemName": $0.itemName,
                                "changeType": $0.changeTypeRaw,
                                "fromValue": Self.jsonOptional($0.fromValue),
                                "toValue": $0.toValue,
                                "reason": $0.reason,
                                "isAccepted": $0.isAccepted,
                                "scope": $0.scopeRaw
                            ] as [String: Any]
                        }
                    ] as [String: Any]
                }
                document["templates"] = templates.map { template in
                    [
                        "id": template.id.uuidString,
                        "name": template.name,
                        "kind": template.kindRaw,
                        "scope": template.scopeRaw,
                        "items": templateItems.filter { $0.templateID == template.id }.map {
                            [
                                "name": $0.name,
                                "category": $0.category,
                                "quantity": $0.quantity,
                                "unit": $0.unit,
                                "importance": $0.importanceRaw,
                                "requiresPeerVerification": $0.requiresPeerVerification
                            ] as [String: Any]
                        }
                    ] as [String: Any]
                }
            }

            let data = try JSONSerialization.data(
                withJSONObject: document,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            )
            let stamp = ISO8601DateFormatter().string(from: Date())
                .replacingOccurrences(of: ":", with: "-")
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("DaiQi-Export-\(stamp)")
                .appendingPathExtension("json")
            try data.write(to: url, options: .atomic)
            return url
        }
    }

    func deleteHistoryAndLearning() async throws {
        let modelContainer = self.modelContainer
        try await MainActor.run {
            let context = modelContainer.mainContext
            let historicalActivities = try context.fetch(FetchDescriptor<TripActivity>())
                .filter { [.completed, .archived].contains($0.status) }
            for activity in historicalActivities {
                try LocalActivityRepository(context: context).deleteActivity(activity)
            }
            try Self.deleteAll(ReviewEntry.self, context: context)
            try Self.deleteAll(TemplateChange.self, context: context)
            try Self.deleteAll(PostTripReview.self, context: context)
            try Self.deleteAll(TemplateItem.self, context: context)
            try Self.deleteAll(PackingTemplate.self, context: context)
            try context.save()
        }
    }

    func deleteAccount(reauthenticationToken: Data) async throws {
        guard !reauthenticationToken.isEmpty else {
            throw LocalDataServiceError.reauthenticationRequired
        }
        try await deletePrivateCloudActivities()
        let modelContainer = self.modelContainer
        try await MainActor.run {
            let context = modelContainer.mainContext
            try Self.deleteAll(ReviewEntry.self, context: context)
            try Self.deleteAll(TemplateChange.self, context: context)
            try Self.deleteAll(PostTripReview.self, context: context)
            try Self.deleteAll(TemplateItem.self, context: context)
            try Self.deleteAll(PackingTemplate.self, context: context)
            try Self.deleteAll(OperationEvent.self, context: context)
            try Self.deleteAll(PackingItem.self, context: context)
            try Self.deleteAll(ManagedProfile.self, context: context)
            try Self.deleteAll(ActivityMember.self, context: context)
            try Self.deleteAll(TripActivity.self, context: context)
            try Self.deleteAll(UserPreferences.self, context: context)
            try Self.deleteAll(CloudRecordCache.self, context: context)
            try Self.deleteAll(CloudSyncStateCache.self, context: context)
            try context.save()
        }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    private func deletePrivateCloudActivities() async throws {
        let database = CKContainer(identifier: cloudContainerIdentifier).privateCloudDatabase
        let zones = try await database.allRecordZones()
        for zone in zones where zone.zoneID.zoneName.hasPrefix("Activity-") {
            _ = try await database.deleteRecordZone(withID: zone.zoneID)
        }
    }

    @MainActor
    private static func deleteAll<Model: PersistentModel>(
        _ type: Model.Type,
        context: ModelContext
    ) throws {
        let models = try context.fetch(FetchDescriptor<Model>())
        models.forEach { context.delete($0) }
    }

    private static func iso(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }

    private static func jsonOptional(_ value: String?) -> Any {
        value ?? NSNull()
    }

    private static func itemDictionary(_ item: PackingItem) -> [String: Any] {
        [
            "id": item.id.uuidString,
            "name": item.name,
            "category": item.category,
            "quantity": item.quantity,
            "unit": item.unit,
            "importance": item.importanceRaw,
            "status": item.statusRaw,
            "requiresPeerVerification": item.requiresPeerVerification,
            "storageLocation": item.storageLocation,
            "reason": item.reason,
            "source": item.sourceRaw,
            "problemNote": item.problemNote
        ]
    }

    private static func memberDictionary(_ member: ActivityMember) -> [String: Any] {
        [
            "id": member.id.uuidString,
            "displayName": member.displayName,
            "role": member.roleRaw,
            "invitationStatus": member.invitationStatusRaw
        ]
    }

    private static func profileDictionary(_ profile: ManagedProfile) -> [String: Any] {
        [
            "id": profile.id.uuidString,
            "name": profile.name,
            "kind": profile.kindRaw,
            "managerMemberID": profile.managerMemberID.uuidString,
            "note": profile.note
        ]
    }

    private static func eventDictionary(_ event: OperationEvent) -> [String: Any] {
        [
            "id": event.id.uuidString,
            "itemID": jsonOptional(event.itemID?.uuidString),
            "action": event.actionRaw,
            "actorID": event.actorID,
            "occurredAt": iso(event.occurredAt),
            "note": jsonOptional(event.note),
            "syncState": event.syncStateRaw
        ]
    }
}

enum LocalDataServiceError: LocalizedError {
    case reauthenticationRequired

    var errorDescription: String? {
        "必須先使用 Apple 重新驗證，才能刪除帳號資料。"
    }
}
